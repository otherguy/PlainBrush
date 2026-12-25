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
                FloatingBrush(handle: "diamondclean-9000", color: handle.color, reading: handle.history.reading)
                HandleColorPicker(color: handle.color, pick: pick)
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
    let color: HandleColor
    let pick: (HandleColor) -> Void

    var body: some View {
        HStack(spacing: 14) {
            ForEach(HandleColor.allCases, id: \.self) { choice in
                Button { pick(choice) } label: {
                    Circle()
                        .fill(LinearGradient(
                            colors: choice.gradient.map { Color(cgColor: $0.color) }, startPoint: .bottom, endPoint: .top
                        ))
                        .stroke(.secondaryInk.opacity(0.4))
                        .frame(width: 44, height: 44)
                        .padding(5)
                        .overlay { if choice == color { Circle().stroke(.fresh, lineWidth: 3) } }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(choice.name))
                .accessibilityAddTraits(choice == color ? .isSelected : [])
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
        }
    }
}

#Preview {
    @Previewable @State var color = HandleColor.purple
    HandleColorPicker(color: color) { color = $0 }
        .padding()
        .background(.page)
}
