import BrushKit
import SwiftUI

struct BrushPage: View {
    let handle: HandleReading
    let sessions: [StoredSession]

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView {
                    brush.frame(height: 360)
                    values
                }
            } else {
                HStack(spacing: 0) {
                    brush.containerRelativeFrame(.horizontal) { width, _ in width * 0.4 }
                    values
                }
                .frame(maxHeight: 560)
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .background(.page)
    }

    private var brush: some View {
        FloatingBrush(
            handle: "diamondclean-9000", color: .purple, battery: handle.battery, head: handle.head.map(HeadLook.init)
        )
    }

    @ViewBuilder private var values: some View {
        if let head = handle.head {
            VStack(spacing: 12) {
                BristleRing(head: head, sessions: sessions)
                HeadLabel(head: head, handle: handle)
            }
            .padding(typeSize.isAccessibilitySize ? .horizontal : .trailing)
            .frame(maxWidth: .infinity)
        }
    }

    init(_ demo: DemoBrush) {
        handle = demo.reading
        sessions = demo.sessions
    }
}

#Preview("Known head") { BrushPage(DemoBrush()) }
#Preview("Unknown head, low battery") { BrushPage(DemoBrush(ringID: 99, battery: 15)) }
