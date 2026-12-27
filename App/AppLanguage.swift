import SwiftUI

extension View {
    /// Shows the texts, numbers and dates of a view in the language that the user chose in the settings.
    /// Sheets of iOS, such as the pairing sheet, keep the language of the system.
    func inChosenLanguage() -> some View { modifier(ChosenLanguage()) }
}

private struct ChosenLanguage: ViewModifier {
    @AppStorage(LanguagePicker.key) private var language = ""
    @Environment(\.locale) private var systemLocale

    /// Not with `transformEnvironment`, because an open sheet then shows only the first new language.
    func body(content: Content) -> some View { content.environment(\.locale, locale) }

    private var locale: Locale {
        guard !language.isEmpty, language != systemLocale.language.languageCode?.identifier else { return systemLocale }
        var chosen = Locale.Components(languageCode: .init(language))
        // Not a part of the language, because VoiceOver reads the numbers and dates of "Slovak in the USA" in the system voice.
        chosen.region = systemLocale.region
        // The user sets 12 or 24 hours in iOS, for all languages.
        chosen.hourCycle = systemLocale.hourCycle
        return Locale(components: chosen)
    }
}

/// Offers the language of the system and each language of the app, by its own name and with a flag.
struct LanguagePicker: View {
    static let key = "language"

    /// Empty for the language of the system.
    @AppStorage(key) private var language = ""

    var body: some View {
        Picker("Language", selection: $language) {
            Text("System").tag("")
            ForEach(Bundle.main.localizations.sorted(), id: \.self) { language in
                let locale = Locale(identifier: language)
                let name = locale.localizedString(forLanguageCode: language)?.capitalized(with: locale) ?? language
                Text(verbatim: "\(Self.flag(of: language)) \(name)").tag(language)
            }
        }
    }

    /// The flag of the region that the system assumes for a language, made of the two letters of the region code.
    private static func flag(of language: String) -> String {
        let region = Locale.Language(identifier: Locale.Language(identifier: language).maximalIdentifier).region?.identifier ?? ""
        return String(String.UnicodeScalarView(region.unicodeScalars.compactMap { Unicode.Scalar($0.value + 0x1F1A5) }))
    }
}
