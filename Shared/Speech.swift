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
        AccessibilityNotification.Announcement(string(in: locale)).post()
    }
}

extension Duration {
    /// For VoiceOver: "2 minutes, 5 seconds". The text "2:05" can also be a time of day.
    var spoken: Text { Text(self, format: .units(allowed: [.minutes, .seconds], width: .wide)) }
}
