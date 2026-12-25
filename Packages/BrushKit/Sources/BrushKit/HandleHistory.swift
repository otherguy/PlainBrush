import Foundation

/// What this device keeps of a handle: the last known values and all sessions.
public struct HandleHistory: Codable, Equatable, Sendable {
    public private(set) var reading = HandleReading()
    /// The time of the last known values.
    public private(set) var readAt: Date?
    /// The newest session first.
    public private(set) var sessions: [StoredSession] = []
    /// The number of the newest session in the last save. After a reset of its memory, the handle starts again at 1.
    var newestSaved: Int? { sessions.first?.number }

    /// Keeps the values of a connected handle that stay true without a connection.
    mutating func keep(_ reading: HandleReading, at date: Date) {
        self.reading = reading
        self.reading.endConnection()
        readAt = date
    }

    /// Adds the sessions of one load, the newest first.
    mutating func add(_ loaded: [StoredSession]) { sessions.insert(contentsOf: loaded, at: 0) }
}
