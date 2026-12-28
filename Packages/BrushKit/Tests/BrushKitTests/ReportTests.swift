@testable import BrushKit
import Foundation
import Testing

@MainActor
struct ReportTests {
    private let id = UUID()

    private func record(_ handle: SimulatedHandle) async throws -> BrushRecording {
        try await BrushRecording.record(id, over: handle, listening: .milliseconds(20)) { _ in }
    }

    /// Lists the given characteristics in one service. All of them can be read and report their changes.
    private func service(_ characteristics: CharacteristicID...) -> HandleService {
        HandleService(id: "0001", characteristics: characteristics.map { HandleCharacteristic(id: $0, properties: [.read, .notify]) })
    }

    @Test func recordsWhatAnUnknownBrushSays() async throws {
        let handle = SimulatedHandle(sessions: 1)
        let unknown: CharacteristicID = "5F78DF94-798C-46F5-990A-855B673FBB85"
        handle.services = [service(.modelNumber, unknown)]
        handle.broadcasts = [Broadcast(name: "Oclean X Pro", services: ["8082CAA8-41A6-4021-91C6-56F9B954CC18"])]
        handle.notify(.modelNumber, Data("OCLEANY3".utf8))
        handle.notify(unknown, Data(hex: "0303"))
        handle.onSubscribe = { if $0 == unknown { handle.notify(unknown, Data(hex: "2a4223")) } }

        let text = try await record(handle).text(software: "Plain Brush 1.0.0 (12), iOS 26.4")

        #expect(text.contains("App: Plain Brush 1.0.0 (12), iOS 26.4"))
        #expect(text.contains("Name: Oclean X Pro"))
        #expect(text.contains("2A24 (read, notify): 4f434c45414e5933 \"OCLEANY3\""))
        #expect(text.contains("\(unknown) (read, notify): 2a4223"))
        #expect(text.contains(/sent after \d\.\d s: 2a4223/))
        #expect(handle.writes == 0)
        #expect(!handle.isConnected)
    }

    @Test func leavesOutWhatIdentifiesTheOwner() async throws {
        let handle = SimulatedHandle(sessions: 1), other: CharacteristicID = "4330", address: CharacteristicID = "4360"
        handle.services = [service(.serialNumber, "2A23", .headChip, .clock, .sessionData, other, address, .headRing)]
        handle.notify(.serialNumber, Data("SECRETID\0\0".utf8))
        handle.notify("2A23", Data(hex: "a1a2a3fffea4a5a6"))
        handle.notify(.headChip, Data(hex: "04aabbccddeeff"))
        handle.notify(.sessionData, Data(hex: "00c191aa0105008c00a0"))
        handle.notify(other, Data("12SECRETID34".utf8))
        handle.notify(address, Data(hex: "00a6a5a4a3a2a100"))
        handle.notify(.headRing, Data(hex: "0a00"))

        let text = try await record(handle).text(software: "")

        for id in [.serialNumber, "2A23", .headChip, .clock, .sessionData, other, address] as [CharacteristicID] {
            #expect(text.contains("\(id) (read, notify): hidden, "), "\(id)")
        }
        #expect(text.contains("42C0 (read, notify): 0a00"))
        #expect(!text.contains(Data("SECRETID".utf8).hex))
    }

    /// The hidden values of an Oral-B, and the replies and the sessions of an Oclean. Only those of the last brushing of an Oral-B
    /// can be in a report.
    @Test(arguments: [
        ("A0F0FF01-5047-4D53-8208-4F72616C2D42", false), ("A0F0FF03-5047-4D53-8208-4F72616C2D42", false),
        ("A0F0FF22-5047-4D53-8208-4F72616C2D42", true), ("A0F0FF23-5047-4D53-8208-4F72616C2D42", true),
        ("A0F0FF29-5047-4D53-8208-4F72616C2D42", true), ("A0F0FF2E-5047-4D53-8208-4F72616C2D42", false),
        ("5F78DF94-798C-46F5-990A-855B673FBB86", false), ("5F78DF94-798C-46F5-990A-855B673FBB90", false),
        ("6C290D2E-1C03-ACA1-AB48-A9B908BAE79E", false)
    ])
    func hidesPersonalValuesOfOtherBrands(id: String, isOfLastBrushing: Bool) {
        let id = CharacteristicID(rawValue: id), value = Data(hex: "1a0215102c1c")
        let recording = BrushRecording(services: [service(id)], values: [id: value], sent: [id: [.init(value: value)]])
        let text = recording.text(software: "")
        #expect(text.contains("s: hidden, 6 bytes"))
        #expect(!text.contains(value.hex))
        #expect(recording.text(software: "", withLastBrushing: true).contains(value.hex) == isOfLastBrushing)
    }

    /// The developer must know whether the app can read the last session, but not when the user brushed or for how long.
    @Test(arguments: [
        (CapturedOralB.session(), "hidden, 21 bytes, a session"), (Data(repeating: 0x44, count: 23), "hidden, 23 bytes, no session")
    ])
    func tellsWhetherAnOralBHasASession(record: Data, answer: String) {
        let text = BrushRecording(services: [service(.oralBSession)], values: [.oralBSession: record]).text(software: "")
        #expect(text.contains("\(CharacteristicID.oralBSession) (read, notify): \(answer)\n"))
    }

    /// An iO that has a last session. One more value repeats its Bluetooth address.
    private var oralB: BrushRecording {
        let address = Data(hex: "0605040302b0"), other: CharacteristicID = "4330"
        return BrushRecording(
            broadcasts: [Broadcast(oralB: CapturedOralB.idle)], services: [service(.oralBAddress, .oralBClock, .oralBSession, other)],
            values: [
                .oralBAddress: address, .oralBClock: .littleEndian(800_000_400, bytes: 4), .oralBSession: CapturedOralB.session(), other: address
            ]
        )
    }

    /// The last brushing and the clock explain why the app shows a wrong date or no session. The address explains nothing.
    @Test func hasTheLastBrushingButNotTheAddress() {
        let report = Report(about: oralB, software: "")
        #expect(report.hasLastBrushing)
        for text in [report.data, report.mail, report.copy] {
            #expect(text.contains("\(CapturedOralB.session().hex), a session\n"))
            #expect(text.contains(Data.littleEndian(800_000_400, bytes: 4).hex))
            #expect(!text.contains("0605040302b0"))
        }
    }

    @Test func leavesOutTheLastBrushingWhenTheUserWantsIt() {
        var report = Report(about: oralB, software: "")
        report.includesLastBrushing = false
        for text in [report.data, report.mail, report.copy] {
            #expect(text.contains("hidden, 21 bytes, a session\n"))
            #expect(!text.contains(CapturedOralB.session().hex))
            #expect(!text.contains(Data.littleEndian(800_000_400, bytes: 4).hex))
        }
        #expect(report.hasLastBrushing)
    }

    /// Everybody can read an issue on GitHub.
    @Test func neverHasTheLastBrushingInTheTextForGitHub() {
        let report = Report(about: oralB, software: "")
        #expect(report.includesLastBrushing)
        #expect(report.publicData.contains("hidden, 21 bytes, a session\n"))
        #expect(!report.publicData.contains(CapturedOralB.session().hex))
    }

    /// A Sonicare gives a session only after a write, and a recording writes nothing.
    @Test func hasNoLastBrushingOfASonicare() {
        let recording = BrushRecording(services: [service(.clock)], values: [.clock: .littleEndian(1_800_000_000, bytes: 4)])
        let report = Report(about: recording, software: "")
        #expect(!report.hasLastBrushing)
        #expect(report.data == report.publicData)
        #expect(report.data.contains("hidden, 4 bytes"))
    }

    /// The charger of an iO has the same company as the handle, and sends its Bluetooth address.
    @Test func hidesTheAddressOfACharger() {
        let data = Data(hex: "dc0008a2000304010102030405060088")
        let text = BrushRecording(broadcasts: [Broadcast(manufacturerData: data)]).text(software: "")
        #expect(text.contains("manufacturer data: hidden, 16 bytes"))
    }

    /// A value can repeat what the app hides in another place.
    @Test func hidesARepeatedIdentifier() {
        let broadcast = Broadcast(name: "LFTB01-P-1DEE", manufacturerData: Data(hex: "a6a5a4a3a2a1"))
        let values: [CharacteristicID: Data] = [
            "4330": Data(hex: "01a6a5a4a3a2a1"), "4350": Data(hex: "a1a2a3a4a5a6"), "4360": Data("LFTB01-P-1DEE".utf8), "4410": Data(hex: "0a0b")
        ]
        let sent: [CharacteristicID: [BrushRecording.Sent]] = [
            "4410": [.init(value: Data("SECRETID".utf8))], .serialNumber: [.init(value: Data("SECRETID".utf8))]
        ]
        let services = [service("4330", "4350", "4360", "4410", .serialNumber)]
        let text = BrushRecording(broadcasts: [broadcast], services: services, values: values, sent: sent).text(software: "")
        for id in ["4330", "4350", "4360"] { #expect(text.contains("\(id) (read, notify): hidden, "), "\(id)") }
        #expect(text.contains(/4410 \(read, notify\): 0a0b\n    sent after .+ s: hidden, 8 bytes/))
    }

    /// The channels for firmware updates, and a value of Sonicare without a known meaning.
    @Test func subscribesToNoChannelWithAnotherPurpose() async throws {
        let handle = SimulatedHandle(sessions: 1)
        handle.services = [service("A6510002", "A0F0FF80-5047-4D53-8208-4F72616C2D42", "4140", .battery)]
        _ = try await record(handle)
        #expect(handle.subscriptions == [.battery])
    }

    /// The DiamondClean 9000 has an empty system ID.
    @Test func showsValuesNextToAnEmptySystemID() {
        let services = [service("2A23", "4330", "2A50")]
        let values: [CharacteristicID: Data] = ["2A23": Data(count: 8), "4330": Data(count: 20), "2A50": Data(hex: "02000000000001")]
        let text = BrushRecording(services: services, values: values).text(software: "")
        #expect(text.contains("4330 (read, notify): \(String(repeating: "00", count: 20))"))
        #expect(text.contains("2A50 (read, notify): 02000000000001"))
    }

    @Test(arguments: [
        ("LFTB01-P-1DEE", "Name: LFTB01-P-…"), ("Oclean X Pro", "Name: Oclean X Pro"), ("Philips Sonicare", "Name: Philips Sonicare")
    ])
    func hidesTheEndOfANameThatIsANumber(name: String, line: String) {
        #expect(BrushRecording(broadcasts: [Broadcast(name: name)]).text(software: "").contains(line + "\n"))
    }

    /// The developer sees what changes when the brushing starts.
    @Test func tellsWhenEachNewBroadcastCame() {
        let start = ContinuousClock.now, idle = Data(hex: "dc000301"), running = Data(hex: "dc000303")
        let broadcasts = [(0.5, idle), (1.5, idle), (6.25, running)].map { seconds, data in
            Broadcast(manufacturerData: data, time: start + .seconds(seconds))
        }
        let text = BrushRecording(start: start, broadcasts: broadcasts).text(software: "")
        #expect(text.contains("Broadcast after 0.5 s\n  manufacturer data: dc000301\nBroadcast after 6.2 s\n  manufacturer data: dc000303"))
        #expect(!text.contains("1.5 s"))
    }

    /// The broadcast of an Oclean holds its Bluetooth address. The one of an Oral-B is its live data.
    @Test func showsOnlyBroadcastsWithoutAnAddress() {
        let oclean = Broadcast(name: nil, manufacturerData: Data(hex: "a6a5a4a3a2a1"), serviceData: ["FEF5": Data(hex: "b1b2")])
        let oralB = Broadcast(name: nil, manufacturerData: Data(hex: "dc00062003000000010100"))
        let text = BrushRecording(broadcasts: [oclean, oralB]).text(software: "")
        #expect(text.contains("manufacturer data: hidden, 6 bytes"))
        #expect(text.contains("service data FEF5: hidden, 2 bytes"))
        #expect(text.contains("manufacturer data: dc00062003000000010100"))
    }

    /// An Oral-B sends its live data also without a connection.
    @Test func recordsTheBroadcastsOfABrushThatDoesNotConnect() async throws {
        let handle = SimulatedHandle(sessions: 1), running = "dc00062003000000010100"
        handle.refusesConnections = true
        await #expect(throws: BrushError.timedOut("connect")) { try await record(handle) }
        handle.broadcasts = ["dc00062002000000010100", running].map { Broadcast(manufacturerData: Data(hex: $0)) }
        let text = try await record(handle).text(software: "")
        #expect(text.contains("No connection: timedOut(\"connect\")"))
        #expect(text.contains("manufacturer data: \(running)"))
    }

    /// Without a movement, a Sonicare falls asleep a few seconds after the page of the app has disconnected from it.
    @Test func connectsBeforeTheBrushFallsAsleep() async throws {
        let handle = SimulatedHandle(sessions: 1)
        handle.awake = .seconds(5)
        handle.broadcasts = [Broadcast(name: "Philips Sonicare")]
        handle.services = [service(.modelNumber)]
        let text = try await record(handle).text(software: "")
        #expect(text.contains("Name: Philips Sonicare"))
        #expect(text.contains("\"HX991X\""))
    }

    @Test func keepsWhatItReadBeforeTheConnectionEnds() async throws {
        let handle = SimulatedHandle(sessions: 1)
        handle.services = [service(.modelNumber, .firmware)]
        handle.onRead = { if $0 == .modelNumber { handle.disconnect() } }
        let text = try await record(handle).text(software: "")
        #expect(text.contains("\"HX991X\""))
        #expect(text.contains("2A26 (read, notify): not read"))
        #expect(text.contains("The connection ended early"))
    }

    @Test func tellsWhichValuesTheBrushRefuses() async throws {
        let handle = SimulatedHandle(sessions: 1)
        handle.services = [service(.modelNumber, "4330")]
        handle.refused = ["4330"]
        let text = try await record(handle).text(software: "")
        #expect(text.contains("4330 (read, notify): no answer"))
        #expect(!text.contains("The connection ended early"))
    }

    /// An Oral-B can end the connection when the brushing starts. It then sends its live data in broadcasts.
    @Test func recordsTheBroadcastsAfterTheConnectionEnds() async throws {
        let handle = SimulatedHandle(sessions: 1)
        handle.services = [service(.modelNumber)]
        handle.onRead = { _ in
            handle.disconnect()
            handle.broadcasts = [Broadcast(manufacturerData: Data(hex: "dc00062003000000010100"))]
        }
        #expect(try await record(handle).text(software: "").contains("manufacturer data: dc00062003000000010100"))
    }

    @Test func endsWhenTheUserCloses() async throws {
        let handle = SimulatedHandle(sessions: 1)
        let task = Task { try await BrushRecording.record(id, over: handle, listening: .seconds(60)) { _ in } }
        try await Task.sleep(for: .milliseconds(20))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(!handle.isConnected)
    }

    @Test func doesNotAskToTurnTheBrushOnAfterTheUserCloses() async {
        let handle = SimulatedHandle(sessions: 1)
        handle.services = [service(.modelNumber)]
        var stages: [BrushRecording.Stage] = []
        let task = Task { try await BrushRecording.record(id, over: handle) { stages.append($0) } }
        handle.onRead = { _ in task.cancel() }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(stages == [.searching, .reading])
    }

    @Test func offersAMailAndAnIssue() {
        let report = Report(about: BrushRecording(broadcasts: [Broadcast(name: "Oclean X Pro")]), software: "")
        #expect(report.mail.contains("Name: Oclean X Pro"))
        let form = "https://github.com/otherguy/PlainBrush/issues/new?template=brush.yml&title="
        #expect(report.issueURL.absoluteString == form + "Toothbrush:%20Oclean")
    }

    /// The link has only the title. GitHub gets the other data when the user pastes it there.
    @Test(arguments: [
        ("Philips Sonicare", "HX991X", "Toothbrush: Philips Sonicare HX991X"),
        // These model numbers have a number of the brush in them.
        ("Philips Sonicare", "HX991X-SECRETID", "Toothbrush: Philips Sonicare HX991X"),
        ("Oral-B Toothbrush", "IO-SECRETID", "Toothbrush: Oral-B"),
        ("LFTB01-P-1DEE", "LFTB01-P-1DEE", "Toothbrush: Laifen"),
        ("Brush of Alex", nil, "Toothbrush: unknown model"),
        (nil, nil, "Toothbrush: unknown model")
    ])
    func namesOnlyTheBrandAndTheModelInTheTitle(name: String?, model: String?, title: String) {
        let values = model.map { [CharacteristicID.modelNumber: Data($0.utf8)] } ?? [:]
        let url = Report(about: BrushRecording(broadcasts: [Broadcast(name: name)], values: values), software: "").issueURL
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        #expect(items?.first { $0.name == "title" }?.value == title)
    }
}
