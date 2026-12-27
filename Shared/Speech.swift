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

extension Int {
    /// Shows "86%", the same in every language. VoiceOver says the word, because it has several forms in Slovak and Czech.
    /// A `Text` inside another one loses its label, so `text` makes the whole text twice: with the sign to show and the word to say.
    func percent(in text: (Text) -> Text) -> Text {
        text(Text(verbatim: "\(self)%")).accessibilityLabel(text(Text("\(self) percent")))
    }
}

extension Text {
    /// For a name that is the same English words in every language. VoiceOver reads it in the English that the user set in the system.
    var inEnglish: Text {
        let languages = Locale.preferredLanguages.map(Locale.Language.init(identifier:))
        return typesettingLanguage(languages.first { $0.languageCode == .english } ?? .init(languageCode: .english))
    }
}

extension Duration {
    /// For VoiceOver: "2 minutes, 5 seconds". The text "2:05" can also be a time of day.
    var spoken: Text { Text(self, format: .units(allowed: [.minutes, .seconds], width: .wide)) }
}
