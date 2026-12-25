import BrushKit
import SwiftUI

/// The page of an app without a handle.
struct StartPage: View {
    let addBrush: () -> Void
    let showDemo: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                FloatingBrush(color: .purple, reading: DemoBrush().reading)
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.56 }
                Text(verbatim: "Plain Brush")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("Your brushing and the wear of your brush head. No account, no ads, and all data stays on this device.")
                    .foregroundStyle(.secondaryInk)
                    .multilineTextAlignment(.center)
                if typeSize.isAccessibilitySize { buttons }
            }
            .padding(.horizontal, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        // Buttons with large text would cover the text of the page, so they scroll with it.
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { buttons.padding(.horizontal, 24) }
        }
        .tint(.fresh)
        .background(.page)
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            AddBrushButton(action: addBrush)
            Button(action: showDemo) {
                Text("Try a Demo Brush")
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
            }
        }
    }
}

struct AddBrushButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Add Your Brush").frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(.fresh)
    }
}

#Preview { StartPage {} showDemo: {} }
