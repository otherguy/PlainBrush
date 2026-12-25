import BrushKit
import SwiftUI

/// The handle does not report its colour, so the user picks it once.
struct ColorChoice: View {
    @Binding var color: HandleColor
    let head: HeadLook?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                FloatingBrush(handle: "diamondclean-9000", color: color, battery: nil, head: head)
                HStack(spacing: 20) {
                    ForEach(HandleColor.allCases, id: \.self) { choice in
                        Button { color = choice } label: {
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
    ColorChoice(color: $color, head: DemoBrush().reading.head.map(HeadLook.init))
}
