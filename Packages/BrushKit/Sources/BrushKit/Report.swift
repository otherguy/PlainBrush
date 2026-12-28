import Foundation

/// A text for the developer about a brush or a brush head that this version does not know. The user reads it, and sends it
/// as an email or pastes it into an issue on GitHub.
public struct Report: Sendable {
    public static let address = "alex@otherguy.dev"

    /// What the app read, for a page that everybody can read. It does not identify the user, the handle or the head.
    public let publicData: String
    /// The same with the last brushing, or nil when the brush gave none.
    private let dataWithLastBrushing: String?
    /// The user can leave out the last brushing.
    public var includesLastBrushing = true
    private let subject: String
    private let problem: String
    private let questions: String
    /// The form on GitHub, which asks the same questions.
    private let form: String
    private let issueTitle: String

    /// The software names the app and the system, for example "Plain Brush 1.0.0 (12), iOS 26.4".
    public init(about head: BrushHead, on handle: HandleReading, software: String) {
        dataWithLastBrushing = nil
        publicData = """
        Ring ID: \(head.ringID.map(String.init) ?? "not known")
        Kind: \(head.kind.map { "\($0.rawValue) (\($0))" } ?? "not known")
        Limit: \(handle.headLimit.map { "\($0) s" } ?? "not known")
        Used: \(head.useSeconds) s
        Toothbrush: \(handle.modelNumber ?? "not known"), firmware \(handle.firmware ?? "not known")
        App: \(software)
        """
        subject = "New brush head for Plain Brush"
        problem = "Plain Brush does not know my brush head."
        questions = """
        Letters on the neck (for example C3):
        Name on the package:
        Color of the neck:
        Colors of the bristles:

        (A photo of the front of the brush head helps a lot.)
        """
        form = "brush-head"
        issueTitle = "Brush head: \(head.ringID.map { "ring ID \($0)" } ?? "unknown ring ID")"
    }

    public init(about recording: BrushRecording, software: String) {
        publicData = recording.text(software: software)
        dataWithLastBrushing = recording.hasLastBrushing ? recording.text(software: software, withLastBrushing: true) : nil
        subject = "Report about a toothbrush for Plain Brush"
        problem = "This is a report about my toothbrush."
        questions = """
        Brand and full model number (on the package or on the bottom of the handle):
        Color of the handle:
        Is it set up in the app of its brand (yes or no):
        What does not work, if Plain Brush can already show this toothbrush:
        """
        form = "brush"
        issueTitle = "Toothbrush: \(recording.brandAndModel ?? "unknown model")"
    }

    public var hasLastBrushing: Bool { dataWithLastBrushing != nil }

    /// What the user reads and the email has.
    public var data: String { (includesLastBrushing ? dataWithLastBrushing : nil) ?? publicData }

    public var mail: String {
        """
        Hi Alex,

        \(problem) This is the data that the app read:

        \(data)

        This is what I can add:

        \(questions)

        """
    }

    /// The whole email as text, for people without a mail app on the device.
    public var copy: String { "\(Self.address)\n\(subject)\n\n\(mail)" }

    /// Opens the default mail app with a draft. Nothing is sent before the user sends it there.
    public var mailURL: URL {
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = Self.address
        parts.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: mail.replacing("\n", with: "\r\n"))
        ]
        return parts.url!
    }

    /// The form for a new issue with a title. GitHub gets the other data only when the user pastes it, and a long report does
    /// not fit in a link.
    public var issueURL: URL {
        URL(string: "https://github.com/otherguy/PlainBrush/issues/new")!
            .appending(queryItems: [URLQueryItem(name: "template", value: "\(form).yml"), URLQueryItem(name: "title", value: issueTitle)])
    }
}
