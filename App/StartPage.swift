import BrushKit
import SwiftUI

/// The page of an app without a handle.
struct StartPage: View {
    let addBrush: () -> Void
    let showDemo: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                FloatingBrush(handle: "diamondclean-9000", color: .purple, battery: 82, head: DemoBrush().reading.head.map(HeadLook.init))
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.56 }
                Text("Plain Brush")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Your brushing and the wear of your brush head. No account, no ads, and all data stays on this iPhone.")
                    .foregroundStyle(.secondaryInk)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .foregroundStyle(.ink)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                AddBrushButton(action: addBrush)
                Button("Try a Demo Brush", action: showDemo)
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, 24)
        }
        .tint(.fresh)
        .background(.page)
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
