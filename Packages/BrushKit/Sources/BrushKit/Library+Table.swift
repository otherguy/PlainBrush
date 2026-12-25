import Foundation

public extension Library {
    /// All sessions as comma-separated values (RFC 4180), with one row for each session, the newest of a handle first.
    /// The column names stay in English, so that a script can read the table in each language of the app.
    func table() -> String {
        let columns = [
            "brush", "start", "seconds", "target_seconds", "mode", "intensity", "seconds_with_too_much_pressure", "head",
            "head_seconds_used"
        ]
        let rows = handles.flatMap { handle in
            let model = handle.history.reading.model
            return handle.history.sessions.map { session in
                [
                    handle.title, session.startedAt?.formatted(Date.ISO8601FormatStyle(timeZone: .current)),
                    String(session.duration), String(session.target),
                    model.flatMap(session.mode)?.rawValue, session.intensity.map { "\($0)" },
                    session.pressureSeconds.map { String(Int($0.rounded())) },
                    session.head.flatMap { HeadProduct.byRingID[$0.ringID]?.name }, session.head.map { String($0.useSeconds) }
                ].map { $0 ?? "" }
            }
        }
        return ([columns] + rows).map { $0.map(Self.field).joined(separator: ",") + "\r\n" }.joined()
    }

    private static func field(_ text: String) -> String {
        guard text.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return text }
        return "\"\(text.replacing("\"", with: "\"\""))\""
    }
}
