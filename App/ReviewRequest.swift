import BrushKit
import StoreKit
import SwiftUI

/// Asks for a review in the App Store after the third brushing, then after 14 more, and then after each 90. A brushing counts
/// when the app gets its session within five minutes. With two of them a day, the steps are a week and 45 days. iOS shows at
/// most three requests in a year, and after a review the next one only in a new version and after more than 365 days. It does
/// not tell the app about a review. In TestFlight it shows none at all, and in a debug build it shows each one.
struct ReviewRequest: ViewModifier {
    let lastBrushing: StoredSession?
    /// False while the app is in the background or works with the brush.
    let isQuiet: Bool

    @AppStorage("brushingsUntilReviewRequest") private var brushingsLeft = 3
    @AppStorage("hasRequestedReview") private var hasAsked = false
    @State private var isDue = false
    @Environment(\.requestReview) private var requestReview

    /// The first load of a handle brings the sessions from before the app, and the user can come back hours after a brushing.
    private var hasJustBrushed: Bool { lastBrushing?.endedAt.map { $0 > .now - 300 } == true }

    /// True while a sheet, an alert or a popover is open.
    private var isCovered: Bool {
        UIApplication.shared.connectedScenes.contains {
            ($0 as? UIWindowScene)?.keyWindow?.rootViewController?.presentedViewController != nil
        }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: lastBrushing?.id) {
                guard hasJustBrushed else { return }
                brushingsLeft -= 1
                isDue = brushingsLeft <= 0
            }
            .task(id: isDue && isQuiet ? lastBrushing?.id : nil) {
                // The star needs half a second to go. Then the user gets three seconds with the new session.
                guard isDue, isQuiet, await (try? Task.sleep(for: .completionStar + .seconds(3.5))) != nil else { return }
                isDue = false
                // Without a request, the count stays at 0, so the next brushing tries again.
                guard hasJustBrushed, !isCovered else { return }
                brushingsLeft = hasAsked ? 90 : 14
                hasAsked = true
                requestReview()
            }
    }
}
