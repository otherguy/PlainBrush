import Foundation

/// The e-mail that a user can send to the developer when this version does not know a brush head.
/// It leaves out the chip ID and the serial number, because they identify the user's own head and handle.
public struct UnknownHeadMail: Sendable {
    public static let address = "alex@otherguy.dev"
    private static let subject = "New brush head for Plain Brush"

    public let text: String

    /// The version texts name the app and the system, for example "1.0.0 (12)" and "iOS 26.4".
    public init(head: BrushHead, on handle: HandleReading, appVersion: String, system: String) {
        let kind = head.kind.map { "\($0.rawValue) (\($0))" } ?? "not known"
        text = """
        Hi Alex,

        Plain Brush does not know my brush head. This is the data that the app read:

        Ring ID: \(head.ringID.map(String.init) ?? "not known")
        Kind: \(kind)
        Limit: \(handle.headLimit.map { "\($0) s" } ?? "not known")
        Used: \(head.useSeconds) s
        Toothbrush: \(handle.modelNumber ?? "not known"), firmware \(handle.firmware ?? "not known")
        App: Plain Brush \(appVersion), \(system)

        This is what I can add:

        Letters on the neck (for example C3):
        Name on the package:
        Colour of the neck:
        Colours of the bristles:

        (A photo of the front of the brush head helps a lot.)

        """
    }

    /// The whole e-mail as text, for people without a mail app on the device.
    public var copy: String { "\(Self.address)\n\(Self.subject)\n\n\(text)" }

    /// Opens the default mail app with a draft. Nothing is sent before the user sends it there.
    public var url: URL {
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = Self.address
        parts.queryItems = [
            URLQueryItem(name: "subject", value: Self.subject),
            URLQueryItem(name: "body", value: text.replacing("\n", with: "\r\n"))
        ]
        return parts.url!
    }
}
