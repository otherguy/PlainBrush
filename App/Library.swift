import BrushKit
import Foundation

/// A handle that the user added.
struct SavedHandle: Codable, Identifiable {
    /// The identifier that iOS gives to the handle.
    let id: UUID
    var color = HandleColor.purple
    var history = HandleHistory()
}

/// The handles of the user with their sessions, in one file on this iPhone.
@MainActor
@Observable
final class Library {
    private(set) var handles: [SavedHandle] = []
    private let file: URL

    init(file: URL = .applicationSupportDirectory.appending(path: "Handles.json")) {
        self.file = file
        guard let data = try? Data(contentsOf: file) else { return }
        do {
            handles = try JSONDecoder().decode([SavedHandle].self, from: data)
        } catch {
            // The next save must not replace a file that a later version can perhaps read.
            try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970))"))
        }
    }

    subscript(id: UUID) -> SavedHandle? { handles.first { $0.id == id } }

    func add(_ id: UUID) {
        guard self[id] == nil else { return }
        handles.append(SavedHandle(id: id))
        save()
    }

    func update(_ id: UUID, _ change: (inout SavedHandle) -> Void) {
        guard let index = handles.firstIndex(where: { $0.id == id }) else { return }
        change(&handles[index])
        save()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(handles).write(to: file, options: .atomic)
    }
}
