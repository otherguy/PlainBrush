import BrushKit
import SwiftUI

struct BrushPage: View {
    var body: some View {
        BristleRing(sessionsLeft: 167, sessionLimit: 180)
            .frame(maxWidth: 220)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.page)
    }
}

#Preview { BrushPage() }
