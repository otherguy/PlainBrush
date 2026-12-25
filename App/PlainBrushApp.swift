import BrushKit
import SwiftUI

@main
struct PlainBrushApp: App {
    var body: some Scene {
        WindowGroup { BrushPage(DemoBrush()) }
    }
}
