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
                FloatingBrush(color: handle.color, reading: handle.history.reading)
                HandleColorPicker(handle: handle, pick: pick)
            }
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
            .background(.page)
            .navigationTitle("Which Color Is Your Brush?")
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
                        .stroke(.secondaryInk.opacity(0.4))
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
