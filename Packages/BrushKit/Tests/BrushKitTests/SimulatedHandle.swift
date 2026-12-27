@testable import BrushKit
import Foundation
import Testing

/// Answers like a handle whose clock was never set. The captures of an HX991X are the model for the order of its answers.
@MainActor
final class SimulatedHandle: HandleConnection {
    var onEvent: ((ConnectionEvent) -> Void)?
    var onDisconnect: (() -> Void)?
    private(set) var isConnected = false
    let recordTimeout = Duration.milliseconds(200)

    /// Called with the number of record requests so far.
    var onRequest: ((Int) -> Void)?
    /// Reads of these values fail while the connection stays.
    var refused: Set<CharacteristicID> = []
    /// The model does not have these values.
    var missing: Set<CharacteristicID> = []
    /// Requests for records of these types get no answer.
    var silent: Set<RecordType> = []
    /// The routine records of these sessions arrive damaged.
    var damaged: Set<Int> = []
    /// What the handle lists after a connection and sends without one, for a report about it.
    var services: [HandleService] = []
    var broadcasts: [Broadcast] = []
    var refusesConnections = false
    /// How long the handle still accepts a connection. Without a movement it falls asleep.
    var awake = Duration.seconds(30)
    private(set) var subscriptions: Set<CharacteristicID> = []
    var onSubscribe: ((CharacteristicID) -> Void)?
    var onRead: ((CharacteristicID) -> Void)?
    private(set) var writes = 0
    private(set) var clockWrites = 0
    private(set) var requests = 0
    private(set) var reads: [CharacteristicID: Int] = [:]
    /// The monitor switches the pressure stream only between two loads.
    private(set) var isStreaming = false

    private var values: [CharacteristicID: Data] = [.modelNumber: Data("HX991X".utf8), .serialNumber: Data("TEST".utf8)]
    private var clockOffset = Date.now.timeIntervalSince1970 - 28_000_000
    /// The start of each stored session on the clock of the handle.
    private var starts: [Int: Int] = [:]
    private let startOfBrushing: Int
    private var listeners: [UUID: (CharacteristicID, Data) -> Void] = [:]
    private var selectedSession = 0

    /// `kept` is the number of sessions that a handle with a full memory still has.
    init(sessions count: Int, kept: Int? = nil, state: HandleState = .standby, routine: RoutineState = .idle) {
        startOfBrushing = 28_000_000 - 130
        for number in count - (kept ?? count) + 1 ... count { starts[number] = startOfBrushing - (count - number + 1) * 40000 }
        values[.newestSession] = .littleEndian(count, bytes: 2)
        // Until the memory is full, the handle reports one more than its newest number.
        values[.sessionCount] = .littleEndian(kept ?? (count + 1), bytes: 2)
        values[.handleState] = Data([UInt8(state.rawValue)])
        values[.routineState] = Data([UInt8(routine.rawValue)])
    }

    private var clock: Int { Int(Date.now.timeIntervalSince1970 - clockOffset) }

    // MARK: What happens at the handle

    func startMotor() {
        notify(.routineState, Data([1]))
        notify(.handleState, Data([2]))
    }

    /// The end of a routine of full length. The handle lists its session a moment later.
    func completeRoutine() {
        notify(.routineState, Data([3]))
        notify(.routineState, Data([0]))
        notify(.handleState, Data([1]))
    }

    func stopMotor() {
        notify(.routineState, Data([2]))
        notify(.handleState, Data([1]))
    }

    /// The end of a pause.
    func endRoutine() {
        notify(.routineState, Data([4]))
        notify(.handleState, Data([7]))
        notify(.routineState, Data([0]))
    }

    /// A connection that ends during a load leaves the type of its last record selected.
    func select(_ type: RecordType) { values[.recordType] = Data([UInt8(type.rawValue)]) }

    var selectedType: RecordType? { values[.recordType]?.number.flatMap(RecordType.init) }

    /// Stores the brushing that was in progress at the start of the test, and does not report it.
    func storeSession() {
        let number = values[.newestSession]!.number! + 1
        starts[number] = startOfBrushing
        values[.newestSession] = .littleEndian(number, bytes: 2)
    }

    /// Moves the start of a stored session on the clock of the handle, or removes its record. The handle does not use the
    /// number again.
    func setStart(_ start: Int?, of session: Int) { starts[session] = start }

    /// Attaches a head with this ring ID and use, or removes the head.
    func setHead(ringID: Int, use: Int, isReported: Bool = true) {
        values[.headRing] = .littleEndian(ringID, bytes: 2)
        values[.headUse] = .littleEndian(use, bytes: 2)
        values[.headLimit] = .littleEndian(ringID == 0 ? 0 : 21600, bytes: 2)
        values[.headChip] = ringID == 0 ? Data(count: 7) : Data([4, 1, 2, 3, 4, 5, UInt8(ringID)])
        if isReported { notify(.headChip, values[.headChip]!) }
    }

    // MARK: Connection

    func powerOn() async throws {}
    func find(_: UUID?, timeout _: Duration?) async throws {}
    /// The time passes for the handle, but the test does not wait.
    func broadcasts(of _: UUID, for duration: Duration, endsWithFirst: Bool) async throws -> [Broadcast] {
        guard !isConnected, awake > .zero else { return [] }
        if endsWithFirst, let first = broadcasts.first { return [first] }
        awake -= duration
        return broadcasts
    }

    func startListening(to _: UUID, _: @escaping (Broadcast) -> Void) throws {}
    func stopListening() {}

    func connect(timeout _: Duration?) async throws {
        if refusesConnections || awake <= .zero { throw BrushError.timedOut("connect") }
        isConnected = true
    }

    func disconnect() {
        isConnected = false
        onDisconnect?()
    }

    func has(_ id: CharacteristicID) -> Bool { !missing.contains(id) }
    func subscribe(_ id: CharacteristicID) async throws {
        try await wait(for: id)
        subscriptions.insert(id)
        onSubscribe?(id)
    }

    func read(_ id: CharacteristicID) async throws -> Data {
        try await wait(for: id)
        reads[id, default: 0] += 1
        defer { onRead?(id) }
        if refused.contains(id) { throw BrushError.timedOut("read \(id)") }
        if id == .clock { return .littleEndian(clock, bytes: 4) }
        // Both values belong to the selected type, and the handle can keep fewer pressure records than sessions.
        if [.newestSession, .sessionCount].contains(id), selectedType == .pressure { return Data([2]) }
        return values[id] ?? Data([0])
    }

    func write(_ value: Data, to id: CharacteristicID) async throws {
        writes += 1
        guard CharacteristicID.writable.contains(id) else { throw BrushError.notWritable(id) }
        try await wait(for: id)
        switch id {
        case .clock:
            clockWrites += 1
            clockOffset = Date.now.timeIntervalSince1970 - TimeInterval(value.number!)
        case .selectedSession: selectedSession = value.number!
        case .recordType: values[id] = value
        case .sensorMask: isStreaming = value.number! > 0
        case .sessionControl:
            let type = RecordType(rawValue: values[.recordType]!.number!)!, session = selectedSession
            Task {
                try? await Task.sleep(for: .milliseconds(2))
                sendRecord(type, of: session)
            }
        default: break
        }
    }

    func addListener(_ listener: @escaping (CharacteristicID, Data) -> Void) -> UUID {
        let token = UUID()
        listeners[token] = listener
        return token
    }

    func removeListener(_ token: UUID) { listeners[token] = nil }

    private func wait(for id: CharacteristicID) async throws {
        guard isConnected else { throw BrushError.notConnected }
        guard has(id) else { throw BrushError.missing(id) }
        try await Task.sleep(for: .milliseconds(1))
    }

    func notify(_ id: CharacteristicID, _ value: Data) {
        values[id] = value
        for listener in listeners.values { listener(id, value) }
    }

    private func sendRecord(_ type: RecordType, of session: Int) {
        requests += 1
        onRequest?(requests)
        guard isConnected, !silent.contains(type) else { return }
        guard let start = starts[session] else { return notify(.sessionControl, Data([1])) }
        var record = Data(count: type == .head ? 16 : 9)
        if type == .routine {
            record = .littleEndian(start, bytes: 4)
            record.append(.littleEndian(session, bytes: 2))
            record.append(Data(hex: "780078000002"))
        }
        var header = Data.littleEndian(session, bytes: 2)
        header.append(.littleEndian(record.count, bytes: 4))
        header.append(.littleEndian(checksum(record), bytes: 2))
        if type == .routine, damaged.contains(session) { record[0] ^= 0xFF }
        notify(.selectedSession, header)
        notify(.sessionData, Data([0]) + record)
        notify(.sessionControl, Data([0]))
        // The handle repeats the number of its newest session after each transfer.
        notify(.newestSession, values[.newestSession]!)
    }
}

/// Waits until the condition is true, for ten seconds at most.
@MainActor
func wait(until isDone: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(10)
    while !isDone(), ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(1)) }
    #expect(isDone(), "This did not happen within ten seconds.")
}
