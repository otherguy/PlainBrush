@testable import BrushKit
import Foundation
import Testing

@MainActor
struct LibraryTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private var file: URL { folder.appending(path: "Handles.json") }
    private let id = UUID()

    /// Connects the handle and stores what it sends, until the condition is true.
    private func connect(
        _ handle: SimulatedHandle, as id: UUID, in library: Library, until isDone: () -> Bool
    ) async throws {
        let monitor = BrushMonitor(link: handle, searchInterval: .milliseconds(200))
        let run = Task { await monitor.run(handle: id, store: library.store(for: id)) }
        try await wait(until: isDone)
        try await Task.sleep(for: .milliseconds(50))
        run.cancel()
        await run.value
    }

    @Test func comesBackFromItsFile() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3)
        try library.add(id)
        try library.setColor(.pink, of: id)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }

        let copy = try #require(Library(file: file)[id])
        #expect(copy.color == .pink)
        #expect(copy.history.reading.modelNumber == "HX991X")
        #expect(copy.history.readAt != nil)
        #expect(copy.history.sessions.map(\.number) == [3, 2, 1])
        #expect(copy.history.sessions.allSatisfy { $0.startedAt != nil })
    }

    @Test func leavesTheClockWhenTheFileCannotBeWritten() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3)
        try library.add(id)
        // A folder in the place of the file refuses each write, also for an administrator.
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file.appending(path: "x"), withIntermediateDirectories: true)
        // The second read of the newest session comes after the load.
        try await connect(handle, as: id, in: library) { handle.reads[.newestSession, default: 0] >= 2 }
        #expect(handle.clockWrites == 0)
        #expect(library[id]?.history.sessions.isEmpty == true)

        try FileManager.default.removeItem(at: file)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        #expect(library[id]?.history.sessions.count == 3)
        #expect(library[id]?.history.sessions.allSatisfy { $0.startedAt != nil } == true)
    }

    @Test func knowsWhenItsLastLoadEnded() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3)
        try library.add(id)
        try await connect(handle, as: id, in: library) { library[id]?.history.loadedAt != nil }
        let first = try #require(library[id]?.history.loadedAt)

        handle.storeSession()
        handle.onRequest = { _ in handle.disconnect() }
        let requests = handle.requests
        try await connect(handle, as: id, in: library) { handle.requests > requests }
        #expect(library[id]?.history.loadedAt == first)

        handle.onRequest = { _ in }
        try await connect(handle, as: id, in: library) { library[id]?.history.sessions.count == 4 }
        let second = try #require(library[id]?.history.loadedAt)
        #expect(second > first)
        // A load without new sessions counts too.
        try await connect(handle, as: id, in: library) { library[id]?.history.loadedAt != second }
    }

    @Test func keepsTheHistoryOfAHandleThatGetsAnotherIdentifier() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3), other = UUID()
        try library.add(id)
        try library.setColor(.blue, of: id)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }

        try library.add(other)
        let reads = handle.reads[.newestSession, default: 0]
        try await connect(handle, as: other, in: library) { handle.reads[.newestSession, default: 0] > reads + 1 }
        #expect(library.handles.map(\.id) == [other])
        #expect(library[other]?.color == .blue)
        #expect(library[other]?.history.sessions.map(\.number) == [3, 2, 1])
        #expect(library[other]?.history.sessions.allSatisfy { $0.startedAt != nil } == true)
    }

    @Test func bringsTheColorBackWhileTheMotorRuns() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3), other = UUID()
        try library.add(id)
        try library.setColor(.blue, of: id)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }

        handle.startMotor()
        try library.add(other)
        try await connect(handle, as: other, in: library) { handle.isStreaming }
        #expect(library.handles.map(\.id) == [other])
        #expect(library[other]?.color == .blue)
        #expect(library[other]?.history.sessions.count == 3)
    }

    @Test func keepsHandlesWithoutASerialNumberApart() async throws {
        let library = Library(file: file), other = UUID()
        for (id, count) in [(id, 5), (other, 8)] {
            let handle = SimulatedHandle(sessions: count)
            handle.notify(.serialNumber, Data())
            try library.add(id)
            try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        }
        #expect(library[id]?.history.sessions.count == 5)
        #expect(library[other]?.history.sessions.count == 8)
    }

    @Test func removesOneHandle() throws {
        let library = Library(file: file), other = UUID()
        try library.add(id)
        try library.add(other)
        try library.remove(id)
        #expect(Library(file: file).handles.map(\.id) == [other])
    }

    @Test(arguments: [("Anna", "Anna"), ("  Anna \n", "Anna"), ("  ", "DiamondClean 9000"), ("", "DiamondClean 9000")])
    func callsAHandleByItsNameOrItsModel(name: String, title: String) async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 1)
        try library.add(id)
        #expect(library[id]?.title == nil)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }

        try library.setName(name, of: id)
        #expect(Library(file: file)[id]?.title == title)
    }

    @Test(arguments: [
        ("HX999X", [HandleColor.champagne, .blue, .pink, .black]), ("HX960X", [.white, .black, .pink, .whiteGold]),
        ("HX6340   ", [.aqua, .pink, .green, .purple]),
        ("HX9120", [.purple, .blue, .pink, .white, .black, .champagne])
    ])
    func offersTheColorsOfTheModel(number: String, colors: [HandleColor]) async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 1)
        handle.notify(.modelNumber, Data(number.utf8))
        try library.add(id)
        #expect(library[id]?.colors == HandleColor.allCases.filter { $0 != .gold })
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        #expect(library[id]?.colors == colors)
        #expect(library[id]?.color == colors.first)
    }

    @Test func offersAColorThatTheUserPickedBeforeTheModelWasKnown() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 1)
        handle.notify(.modelNumber, Data("HX97XX".utf8))
        try library.add(id)
        try library.setColor(.purple, of: id)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        #expect(library[id]?.colors == [.white, .black, .pink, .whiteGold, .purple])
        #expect(library[id]?.color == .purple)
        try library.setColor(.black, of: id)
        #expect(library[id]?.colors == [.white, .black, .pink, .whiteGold])
    }

    @Test func listsEachSessionThatHealthDoesNotHave() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3), other = UUID()
        try library.add(id)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        #expect(library[id]?.sessionsForHealth.map(\.number) == [3, 2, 1])

        try library.markSavedToHealth(#require(library[id]))
        #expect(Library(file: file)[id]?.sessionsForHealth.isEmpty == true)

        // The same handle with another identifier brings its sessions along.
        try library.add(other)
        let reads = handle.reads[.newestSession, default: 0]
        try await connect(handle, as: other, in: library) { handle.reads[.newestSession, default: 0] > reads + 1 }
        #expect(library[other]?.history.sessions.count == 3)
        #expect(library[other]?.sessionsForHealth.isEmpty == true)
    }

    @Test func writesNoSessionTwiceToHealthWhenAHandleSendsNoSerialNumber() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3)
        try library.add(id)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        try library.markSavedToHealth(#require(library[id]))

        handle.notify(.serialNumber, Data())
        try await connect(handle, as: id, in: library) { library[id]?.serialNumber?.isEmpty == true }
        #expect(library[id]?.sessionsForHealth.isEmpty == true)
    }

    @Test func keepsASessionForHealthThatArrivesDuringTheSave() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 3)
        try library.add(id)
        let before = try #require(library[id])
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        try library.markSavedToHealth(before)
        #expect(library[id]?.sessionsForHealth.count == 3)
    }

    /// Saves one session of a handle, as a load does.
    private func save(_ number: Int, endedAt end: Date?, seconds: Int = 120, on id: UUID, in library: Library) throws {
        let head = StoredSession.HeadUse(chipID: Data(), kind: nil, ringID: 0, useSeconds: 0)
        var session = StoredSession(number: number, startedAt: .now, duration: seconds, pressureSeconds: 0, head: head)
        session.setStart(end.map { $0 - TimeInterval(seconds) })
        try library.store(for: id).save([session])
    }

    @Test func findsTheLastBrushingOfAllHandles() throws {
        let library = Library(file: file), other = UUID(), end = Date(timeIntervalSince1970: 1_800_000_000)
        try library.add(id)
        try library.add(other)
        #expect(library.lastBrushing == nil)

        try save(1, endedAt: end, on: id, in: library)
        try save(2, endedAt: end - 3600, on: other, in: library)
        #expect(library.lastBrushing?.number == 1)
        #expect(library.lastBrushing?.endedAt == end)

        try save(3, endedAt: end + 60, on: other, in: library)
        #expect(library.lastBrushing?.number == 3)
    }

    /// The user can switch the motor on for a moment, and a handle whose clock was never set gives no date.
    @Test func takesNoShortSessionAndNoneWithoutADateAsTheLastBrushing() throws {
        let library = Library(file: file), end = Date(timeIntervalSince1970: 1_800_000_000)
        try library.add(id)
        try save(1, endedAt: end, seconds: 60, on: id, in: library)
        try save(2, endedAt: end + 100, seconds: 59, on: id, in: library)
        try save(3, endedAt: nil, on: id, in: library)
        #expect(library.lastBrushing?.number == 1)
    }

    @Test func writesATableOfAllSessions() async throws {
        let library = Library(file: file), handle = SimulatedHandle(sessions: 2)
        try library.add(id)
        try await connect(handle, as: id, in: library) { handle.clockWrites > 0 }
        try library.setName("Anna, \"upstairs\"", of: id)

        let start = try #require(library[id]?.history.sessions.first?.startedAt)
            .formatted(Date.ISO8601FormatStyle(timeZone: .current))
        let rows = library.table().split(separator: "\r\n")
        #expect(rows.count == 3)
        #expect(rows[0] == "brush,start,seconds,target_seconds,mode,intensity,seconds_with_too_much_pressure,head,head_seconds_used")
        #expect(rows[1] == "\"Anna, \"\"upstairs\"\"\",\(start),120,120,clean,high,0,,")
    }

    @Test func movesADamagedFileAside() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("damaged".utf8).write(to: file)
        let library = Library(file: file)
        #expect(library.handles.isEmpty)
        try library.add(id)
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        #expect(files.count == 2)
        #expect(try files.contains { try Data(contentsOf: $0) == Data("damaged".utf8) })
    }
}
