import BrushKit
import SwiftUI

/// The page of an app without a handle.
struct StartPage: View {
    let addBrush: () -> Void
    let showDemo: () -> Void
    let showSupportedBrushes: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var widthClass

    private var hasTwoColumns: Bool { widthClass.hasTwoColumns }

    var body: some View {
        Columns(hasTwo: hasTwoColumns) {
            firstColumn
        } second: {
            ScrollView {
                VStack(spacing: 32) {
                    text
                    buttons
                }
                .frame(maxWidth: 400)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.center, for: .alignment)
        }
        .scrollBounceBehavior(.basedOnSize)
        .tint(.fresh)
        .background(.page)
    }

    private var firstColumn: some View {
        ScrollView {
            VStack(spacing: 16) {
                FloatingBrush(color: .purple, reading: DemoBrush().reading)
                    .padding(.vertical, hasTwoColumns ? 24 : 0)
                    .containerRelativeFrame(.vertical) { height, _ in hasTwoColumns ? height : height * 0.56 }
                if !hasTwoColumns {
                    text
                    if typeSize.isAccessibilitySize { buttons.padding(.bottom, 24) }
                }
            }
            .padding(.horizontal, 24)
        }
        // Buttons with large text would cover the text of the page, so they scroll with it.
        .safeAreaInset(edge: .bottom) {
            if !hasTwoColumns, !typeSize.isAccessibilitySize { buttons.padding(.horizontal, 24) }
        }
    }

    private var text: some View {
        VStack(spacing: 16) {
            Text(verbatim: "Plain Brush")
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Your brushing and the wear of your brush head. No account, no ads, and all data stays on this device.")
                .foregroundStyle(.secondaryInk)
                .multilineTextAlignment(.center)
        }
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            AddBrushButton(action: addBrush)
            plainButton("Try a Demo Brush", action: showDemo)
            plainButton("Supported Brushes", action: showSupportedBrushes)
        }
    }

    private func plainButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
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
        .tint(.freshFill)
    }
}

/// The button that closes a sheet. Its label is white, so it has the fill color and not the tint of the sheet. Without its own
/// button style, the toolbar gives it the tint of the sheet.
struct DoneButton: ToolbarContent {
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done", role: .confirm, action: action).buttonStyle(.glassProminent).tint(.freshFill)
        }
    }
}

#Preview { StartPage {} showDemo: {} showSupportedBrushes: {} }
