import Foundation
import Observation

/// The colours of the handles. The brush does not report its colour, so the user picks it.
public enum HandleColor: String, CaseIterable, Codable, Sendable {
    case purple, blue, pink, white
}

/// A handle that the user added.
public struct SavedHandle: Codable, Identifiable, Sendable {
    /// The identifier that iOS gives to the handle.
    public let id: UUID
    /// Stays the same when iOS gives another identifier. Nil until the first load.
    var serialNumber: String?
    /// Nil until the user picks a colour.
    var chosenColor: HandleColor?
    public var color: HandleColor { chosenColor ?? .purple }
    public internal(set) var history = HandleHistory()
}

/// The handles of the user with their sessions, in one file on this device.
@MainActor
@Observable
public final class Library {
    public private(set) var handles: [SavedHandle] = []
    private let file: URL

    public init(file: URL) {
        self.file = file
        do {
            handles = try JSONDecoder().decode([SavedHandle].self, from: Data(contentsOf: file))
        } catch CocoaError.fileReadNoSuchFile {
            // The first start.
        } catch {
            // The next save must not replace a file that a later version can perhaps read.
            let copy = file.appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970))")
            try? FileManager.default.moveItem(at: file, to: copy)
        }
    }

    public subscript(id: UUID) -> SavedHandle? { handles.first { $0.id == id } }

    public func add(_ id: UUID) throws {
        guard self[id] == nil else { return }
        try save { $0.append(SavedHandle(id: id)) }
    }

    public func setColor(_ color: HandleColor, of id: UUID) throws {
        try update(id) { $0.chosenColor = color }
    }

    /// Where the values and the sessions of one handle go.
    public func store(for id: UUID) -> BrushMonitor.Store {
        .init(
            newestSaved: { serialNumber in
                try self.recognize(id, serialNumber)
                return self[id]?.history.newestSaved
            },
            save: { sessions in try self.update(id) { $0.history.add(sessions) } },
            keep: { reading in
                if let serialNumber = reading.serialNumber { try? self.recognize(id, serialNumber) }
                try? self.update(id) { $0.history.keep(reading, at: .now) }
            }
        )
    }

    /// iOS can give another identifier to a handle, for example when the user removed it and adds it again. Its serial
    /// number then leads to the colour and the sessions that are already here.
    private func recognize(_ id: UUID, _ serialNumber: String) throws {
        guard let handle = self[id], handle.serialNumber != serialNumber else { return }
        // Two handles that send no serial number are not the same.
        let earlier = serialNumber.isEmpty ? nil : handles.first { $0.serialNumber == serialNumber }
        try save { handles in
            handles.removeAll { $0.id == earlier?.id }
            guard let index = handles.firstIndex(where: { $0.id == id }) else { return }
            handles[index].serialNumber = serialNumber
            handles[index].chosenColor = handle.chosenColor ?? earlier?.chosenColor
            handles[index].history.add(earlier?.history.sessions ?? [])
        }
    }

    private func update(_ id: UUID, _ change: (inout SavedHandle) -> Void) throws {
        guard let index = handles.firstIndex(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
        try save { change(&$0[index]) }
    }

    /// Writes the file first, so that a session counts as saved only when it is safe.
    private func save(_ change: (inout [SavedHandle]) -> Void) throws {
        var changed = handles
        change(&changed)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(changed).write(to: file, options: .atomic)
        handles = changed
    }
}
