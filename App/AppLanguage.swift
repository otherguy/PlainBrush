import SwiftUI

extension View {
    /// Shows the texts, numbers and dates of a view in the language that the user chose in the settings.
    /// Sheets of iOS, such as the pairing sheet, keep the language of the system.
    func inChosenLanguage() -> some View { modifier(ChosenLanguage()) }
}

private struct ChosenLanguage: ViewModifier {
    @AppStorage(LanguagePicker.key) private var language = ""

    func body(content: Content) -> some View {
        content.transformEnvironment(\.locale) { locale in
            if !language.isEmpty { locale = Locale(languageCode: .init(language), languageRegion: locale.region) }
        }
    }
}

/// Offers the language of the system and each language of the app, by its own name.
struct LanguagePicker: View {
    static let key = "language"

    /// Empty for the language of the system.
    @AppStorage(key) private var language = ""

    var body: some View {
        Picker("Language", selection: $language) {
            Text("System").tag("")
            ForEach(Bundle.main.localizations.sorted(), id: \.self) { language in
                let locale = Locale(identifier: language)
                Text(verbatim: locale.localizedString(forLanguageCode: language)?.capitalized(with: locale) ?? language).tag(language)
            }
        }
    }
}

extension LocalizedStringResource {
    /// The text for a place that takes no `Text`, in the language of a view.
    func string(in locale: Locale) -> String {
        var resource = self
        resource.locale = locale
        return String(localized: resource)
    }
}
