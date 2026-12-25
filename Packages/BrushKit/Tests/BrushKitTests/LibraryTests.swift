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
        let deadline = ContinuousClock.now + .seconds(10)
        while !isDone(), ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(1)) }
        #expect(isDone(), "This did not happen within ten seconds.")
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
