import BrushKit
import CryptoKit
import HealthKit

/// Writes sessions to Apple Health. It reads nothing from there.
@MainActor
enum HealthLog {
    private static let store = HKHealthStore()
    private static let type = HKCategoryType(.toothbrushingEvent)

    static var isAllowed: Bool { store.authorizationStatus(for: type) == .sharingAuthorized }

    /// Shows the question of iOS the first time. Returns false when the user does not allow the app to write.
    static func authorize() async -> Bool {
        try? await store.requestAuthorization(toShare: [type], read: [])
        return isAllowed
    }

    /// Writes the sessions that have a date and that Apple Health does not have.
    static func save(_ handle: SavedHandle, in library: Library) async {
        let sessions = handle.sessionsForHealth
        guard isAllowed, !sessions.isEmpty else { return }
        let isOralB = handle.history.reading.model?.brand == .oralB
        let samples = sessions.compactMap { session in
            session.startedAt.map { start in
                HKCategorySample(
                    type: type, value: HKCategoryValue.notApplicable.rawValue, start: start,
                    end: start.addingTimeInterval(TimeInterval(session.duration)),
                    // An Oral-B can make its last session longer after a load. Apple Health then takes the higher version.
                    metadata: [
                        HKMetadataKeySyncIdentifier: identifier(of: session, on: handle), HKMetadataKeySyncVersion: isOralB ? session.duration : 1
                    ]
                )
            }
        }
        do {
            if !samples.isEmpty { try await store.save(samples) }
            try library.markSavedToHealth(handle)
        } catch { /* The next load or the next start of the app tries again. */ }
    }

    /// Stays the same after the app was deleted and installed again, so that Apple Health keeps one copy of a session.
    /// It is a hash, because other apps that can read the sample must not see the serial number.
    private static func identifier(of session: StoredSession, on handle: SavedHandle) -> String {
        let text = "\(handle.serialNumber ?? handle.id.uuidString)/\(session.number)/\(session.clockStamp)"
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
