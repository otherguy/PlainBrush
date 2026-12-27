import Foundation
import Observation

/// The colours of the handles. The brush does not report its colour, so the user picks it.
public enum HandleColor: String, CaseIterable, Codable, Sendable {
    case purple, blue, pink, white, black, champagne, aqua, green
    /// White with a gold panel.
    case whiteGold
}

public extension BrushModel.Family {
    /// The colours that Philips shows for these handles, or all when they are not known.
    var colors: [HandleColor] {
        switch self {
        case .diamondClean9000: [.purple, .blue, .pink, .white, .black]
        case .diamondCleanSmart: [.white, .black, .pink, .blue]
        case .prestige: [.champagne, .blue, .pink, .black]
        case .expertClean: [.white, .black, .pink, .whiteGold]
        case .kids: [.aqua, .pink, .green, .purple]
        // The other colours belong to the front of one family, and the plain handle of an unknown model has no such front.
        case .other: [.purple, .blue, .pink, .white, .black, .champagne]
        }
    }
}

/// A handle that the user added.
public struct SavedHandle: Codable, Identifiable, Sendable {
    /// The identifier that iOS gives to the handle.
    public let id: UUID
    /// Stays the same when iOS gives another identifier. Nil until the first load.
    public internal(set) var serialNumber: String?
    /// Nil until the user gives a name.
    public internal(set) var name: String?
    /// Nil until the user picks a colour.
    var chosenColor: HandleColor?
    public var color: HandleColor { chosenColor ?? colors[0] }
    /// The colours to choose from. Before the first connection, the model is not known, so the user can pick any colour.
    public var colors: [HandleColor] {
        let usual = history.reading.model?.family.colors ?? HandleColor.allCases
        guard let chosenColor, !usual.contains(chosenColor) else { return usual }
        return usual + [chosenColor]
    }

    public internal(set) var history = HandleHistory()
    /// How many of the oldest sessions Apple Health has.
    var savedToHealth: Int?

    /// The name from the user, or else the name of the model, or nil when neither is known.
    public var title: String? { name ?? history.reading.model?.family.name }
    /// The sessions that Apple Health does not have, the newest first.
    public var sessionsForHealth: ArraySlice<StoredSession> { history.sessions.dropLast(savedToHealth ?? 0) }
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

    /// An empty name brings the name of the model back.
    public func setName(_ name: String, of id: UUID) throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        try update(id) { $0.name = name.isEmpty ? nil : name }
    }

    /// Deletes a handle with all its sessions.
    public func remove(_ id: UUID) throws {
        try save { $0.removeAll { $0.id == id } }
    }

    /// Takes the handle as it was before the save, because more sessions can arrive during it.
    public func markSavedToHealth(_ handle: SavedHandle) throws {
        try update(handle.id) { $0.savedToHealth = handle.history.sessions.count }
    }

    /// Where the values and the sessions of one handle go.
    public func store(for id: UUID) -> BrushMonitor.Store {
        .init(
            newestSaved: { serialNumber in
                try self.recognize(id, serialNumber)
                return self[id]?.history.newestSaved
            },
            save: { sessions in try self.update(id) { $0.history.add(sessions, loadedAt: .now) } },
            keep: { reading in
                if let serialNumber = reading.serialNumber { try? self.recognize(id, serialNumber) }
                try? self.update(id) { $0.history.keep(reading, at: .now) }
            }
        )
    }

    /// iOS can give another identifier to a handle, for example when the user removed it and adds it again. Its serial
    /// number then leads to everything that is already here.
    private func recognize(_ id: UUID, _ serialNumber: String) throws {
        guard let handle = self[id], handle.serialNumber != serialNumber else { return }
        // Two handles that send no serial number are not the same.
        let earlier = serialNumber.isEmpty ? nil : handles.first { $0.serialNumber == serialNumber }
        try save { handles in
            handles.removeAll { $0.id == earlier?.id }
            guard let index = handles.firstIndex(where: { $0.id == id }) else { return }
            handles[index].serialNumber = serialNumber
            guard let earlier else { return }
            handles[index].chosenColor = handle.chosenColor ?? earlier.chosenColor
            handles[index].name = handle.name ?? earlier.name
            handles[index].savedToHealth = earlier.savedToHealth
            handles[index].history.add(earlier.history.sessions, loadedAt: earlier.history.loadedAt)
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
