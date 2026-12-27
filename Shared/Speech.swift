import SwiftUI

extension LocalizedStringResource {
    /// The text for a place that takes no `Text`, in the language of a view.
    func string(in locale: Locale) -> String {
        var resource = self
        resource.locale = locale
        return String(localized: resource)
    }

    /// Lets VoiceOver say a change on the screen that the user did not ask for.
    func announce(in locale: Locale) {
        var attributes: [NSAttributedString.Key: Any] = [:]
        // Without a language, VoiceOver reads each text with the voice of the system language. A text in that language has none, so
        // that VoiceOver keeps the voice that the user chose.
        let systemLanguage = Locale.preferredLanguages.first.flatMap { Locale.Language(identifier: $0).languageCode }
        if let language = locale.language.languageCode, language != systemLanguage {
            attributes[.accessibilitySpeechLanguage] = language.identifier
        }
        AccessibilityNotification.Announcement(NSAttributedString(string: string(in: locale), attributes: attributes)).post()
    }
}

extension Duration {
    /// For VoiceOver: "2 minutes, 5 seconds". The text "2:05" can also be a time of day.
    var spoken: Text { Text(self, format: .units(allowed: [.minutes, .seconds], width: .wide)) }
}
