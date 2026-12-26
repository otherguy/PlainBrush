import BrushKit
import SwiftUI

/// The first question about a new handle, because the handle does not report its colour.
struct ColorChoice: View {
    let handle: SavedHandle
    let pick: (HandleColor) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Not the title of the toolbar, because that cuts off a long question.
                Text("Which Color Is Your Brush?")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal)
                    .accessibilityAddTraits(.isHeader)
                FloatingBrush(color: handle.color, reading: handle.history.reading)
                VStack(spacing: 8) {
                    HandleColorPicker(handle: handle, pick: pick)
                    Text(handle.color.name).font(.headline).foregroundStyle(.ink)
                }
            }
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
            .background(.page)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", role: .confirm) { dismiss() } }
            }
        }
        .tint(.fresh)
    }
}

/// One round button for each colour.
struct HandleColorPicker: View {
    let handle: SavedHandle
    let pick: (HandleColor) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(handle.colors, id: \.self) { choice in
                let gradient = HandleLook(handle.history.reading, color: choice).gradient, isChosen = choice == handle.color
                Button { pick(choice) } label: {
                    Circle()
                        .fill(LinearGradient(
                            colors: gradient.map { Color(cgColor: $0.color) }, startPoint: .bottom, endPoint: .top
                        ))
                        .accessibilityIgnoresInvertColors()
                        .overlay { Circle().stroke(.secondaryInk.opacity(0.4)) }
                        .frame(width: 32, height: 32)
                        .padding(4)
                        .overlay { if isChosen { Circle().stroke(.fresh, lineWidth: 2.5) } }
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(choice.name))
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("\(handle.shownTitle), \(Text("Color"))"))
    }
}

extension HandleColor {
    var name: LocalizedStringResource {
        switch self {
        case .purple: "Purple"
        case .blue: "Blue"
        case .pink: "Pink"
        case .white: "White"
        case .black: "Black"
        case .champagne: "Champagne"
        }
    }
}
