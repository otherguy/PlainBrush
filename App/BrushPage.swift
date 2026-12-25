import BrushKit
import SwiftUI

struct BrushPage: View {
    var body: some View {
        HStack(spacing: 0) {
            FloatingBrush(handle: "diamondclean-9000", color: .purple, head: "head-optimal-white")
                .containerRelativeFrame(.horizontal) { width, _ in width * 0.4 }
            BristleRing(used: .sample(26), sessionsLeft: 154)
                .padding(.trailing)
                .frame(maxWidth: .infinity)
        }
        .frame(maxHeight: 560)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.page)
    }
}

#Preview { BrushPage() }
