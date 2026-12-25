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

    private enum CodingKeys: String, CodingKey {
        case lastReading = "reading", readAt, loadedAt, sessions
    }

    /// The last known values. When the handle did not report a head, or only the chip of one, the sessions tell which head
    /// was on last and how long it was used.
    public var reading: HandleReading {
        guard lastReading.head == nil, let head = sessions.lazy.compactMap(\.head).first(where: {
            lastReading.headChip == nil || $0.chipID == lastReading.headChip
        }) else { return lastReading }
        var reading = lastReading
        reading.replaceHead(with: head)
        return reading
    }

    /// Keeps the values of a connected handle that stay true without a connection. When no head is on, the last known head
    /// stays, because nobody reports a head that is attached after the end of the connection.
    mutating func keep(_ reading: HandleReading, at date: Date) {
        let last = lastReading
        lastReading = reading
        lastReading.endConnection()
        if reading.head == nil, last.head != nil, !reading.hasOtherHead(than: last) { lastReading.replaceHead(with: last) }
        readAt = date
    }

    /// Adds the sessions of one load, the newest first.
    mutating func add(_ loaded: [StoredSession], loadedAt date: Date?) {
        sessions.insert(contentsOf: loaded, at: 0)
        loadedAt = date
    }
}
