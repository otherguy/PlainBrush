import BrushKit
import SwiftUI

/// The start page, the demo, or one page for each handle of the user.
struct ContentView: View {
    @State private var library = Library()
    @State private var accessories = Accessories()
    @State private var monitor = BrushMonitor(link: BrushLink())
    @State private var selection: UUID?
    @State private var showsDemo = false
    @Environment(\.scenePhase) private var scenePhase

    private var shown: UUID? { selection ?? library.handles.first?.id }

    /// The handle to connect to. The app is not connected in the background.
    private var wanted: UUID? {
        guard scenePhase != .background, let shown, accessories.allowed?.contains(shown) == true else { return nil }
        return shown
    }

    var body: some View {
        @Bindable var accessories = accessories
        Group {
            if library.handles.isEmpty {
                if showsDemo {
                    BrushPage(DemoBrush(), addBrush: accessories.showPicker)
                } else {
                    StartPage(addBrush: accessories.showPicker) { showsDemo = true }
                }
            } else if library.handles.count == 1 {
                page(library.handles[0])
            } else {
                TabView(selection: Binding { shown } set: { selection = $0 }) {
                    ForEach(library.handles) { page($0).tag($0.id as UUID?) }
                }
                .tabViewStyle(.page)
                .background(.page)
            }
        }
        .preferredColorScheme(.light)
        .task(id: wanted) {
            guard let wanted else { return }
            await monitor.run(handle: wanted, sessions: .init(
                newestSaved: { _ in library[wanted]?.history.newestSaved },
                save: { sessions, _ in library.update(wanted) { $0.history.add(sessions) } }
            ))
        }
        .onChange(of: monitor.status == .connected ? monitor.reading.lasting : nil) { _, reading in
            guard let reading, let handle = monitor.handle else { return }
            library.update(handle) { $0.history.keep(reading, at: .now) }
        }
        // The pairing sheet does not offer a handle that iOS already allows, so each allowed handle gets its page.
        .onChange(of: accessories.allowed) { _, allowed in allowed?.forEach(library.add) }
        .onChange(of: accessories.added) { _, handle in selection = handle ?? selection }
        .sheet(item: $accessories.added) { handle in
            ColorChoice(
                color: Binding { library[handle]?.color ?? .purple } set: { color in library.update(handle) { $0.color = color } },
                head: library[handle]?.history.reading.head.map(HeadLook.init)
            )
        }
        .alert("The Brush Was Not Added", isPresented: $accessories.hasFailed) {} message: {
            Text("Press the power button on your brush, hold it near your iPhone and try again.")
        }
    }

    private func page(_ handle: SavedHandle) -> some View {
        let isConnected = handle.id == monitor.handle && monitor.status == .connected
        return BrushPage(
            color: handle.color, reading: isConnected ? monitor.reading : handle.history.reading,
            sessions: handle.history.sessions, connection: connection(of: handle),
            loadingProgress: isConnected ? monitor.loadingProgress : nil, addBrush: accessories.showPicker
        )
    }

    private func connection(of handle: SavedHandle) -> BrushPage.Connection {
        if let allowed = accessories.allowed, !allowed.contains(handle.id) { return .notAllowed }
        guard handle.id == monitor.handle else { return .searching(handle.history.readAt) }
        return switch monitor.status {
        case .connected: .connected
        case .bluetoothOff: .bluetoothOff
        case .unsupported: .unsupported
        case .notAllowed: .notAllowed
        case .idle, .searching: .searching(handle.history.readAt)
        }
    }
}

extension UUID: @retroactive Identifiable {
    public var id: UUID { self }
}
