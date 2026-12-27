import Foundation

/// What this device keeps of a handle: the last known values and all sessions.
public struct HandleHistory: Codable, Equatable, Sendable {
    private var lastReading = HandleReading()
    /// The time of the last known values.
    public private(set) var readAt: Date?
    /// The time of the last load that reached its end.
    public private(set) var loadedAt: Date?
    /// The newest session first.
    public private(set) var sessions: [StoredSession] = []
    /// The number of the newest session in the last save. After a reset of its memory, the handle starts again at 1.
    var newestSaved: Int? { sessions.first?.number }

    init(modelNumber: String? = nil) { lastReading.modelNumber = modelNumber }

    private enum CodingKeys: String, CodingKey {
        case lastReading = "reading", readAt, loadedAt, sessions
    }

    /// The last known values. When the handle did not send its head, or only the chip of it, the sessions tell which head
    /// was on last and how long it was used.
    public var reading: HandleReading {
        var reading = lastReading
        if reading.head == nil,
           let head = sessions.lazy.compactMap(\.head).first(where: { lastReading.canHaveHead(withChip: $0.chipID) }) {
            reading.replaceHead(with: head)
        }
        return reading
    }

    /// Keeps the values of a connected handle that stay true without a connection, also that no head is on. The values of the
    /// last known head stay when the handle has not sent them again.
    mutating func keep(_ reading: HandleReading, at date: Date) {
        let last = lastReading
        lastReading = reading
        lastReading.endConnection()
        if reading.head == nil, let head = last.head, reading.canHaveHead(withChip: head.chipID) {
            lastReading.replaceHead(with: last)
        }
        readAt = date
    }

    /// Adds the sessions of one load, the newest first. An Oral-B can change its last session after a load, and the new form then
    /// takes the place of the one before it. Returns true for such a change.
    @discardableResult
    mutating func add(_ loaded: [StoredSession], loadedAt date: Date?) -> Bool {
        loadedAt = date
        guard var oldest = loaded.last, let known = sessions.first, oldest.id == known.id else {
            sessions.insert(contentsOf: loaded, at: 0)
            return false
        }
        // Each load gives a slightly different date, because the clock of the handle has only seconds.
        if known.startedAt != nil { (oldest.startedAt, oldest.utcOffset) = (known.startedAt, known.utcOffset) }
        sessions.replaceSubrange(..<1, with: loaded.dropLast() + [oldest])
        return oldest != known
    }
}
