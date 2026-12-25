import BrushKit
import SwiftUI

/// The start page, the demo, or one page for each handle of the user.
struct ContentView: View {
    @State private var library = Library(file: .applicationSupportDirectory.appending(path: "Handles.json"))
    @State private var accessories = Accessories()
    @State private var monitor = BrushMonitor(link: BrushLink())
    @State private var selection: UUID?
    @State private var showsDemo = false
    @State private var showsSettings = false
    @State private var cannotSave = false
    @AppStorage("savesToHealth") private var savesToHealth = false
    @Environment(\.scenePhase) private var scenePhase

    /// The page on the screen. At the start this is the first handle that the app can connect to.
    private var shown: UUID? {
        let ids = library.handles.map(\.id)
        return ids.first { $0 == selection } ?? ids.first(where: isAllowed) ?? ids.first
    }

    /// The handle to connect to. The app is not connected in the background.
    private var wanted: UUID? { scenePhase == .background ? nil : shown.flatMap { isAllowed($0) ? $0 : nil } }

    /// Changes when there are sessions to write to Apple Health. An app in the foreground can always write there.
    private var healthWork: [Int] {
        savesToHealth && scenePhase == .active ? library.handles.map(\.sessionsForHealth.count) : []
    }

    /// The screen stays on during these, because the background ends the connection.
    private var isBusy: Bool { monitor.reading.isBrushing || monitor.loadingProgress != nil }

    var body: some View {
        @Bindable var accessories = accessories
        Group {
            if library.handles.isEmpty {
                if showsDemo {
                    withSettingsButton(BrushPage(DemoBrush(), addBrush: accessories.showPicker))
                } else {
                    withSettingsButton(StartPage(addBrush: accessories.showPicker) { showsDemo = true })
                }
            } else if library.handles.count == 1 {
                page(library.handles[0])
            } else {
                TabView(selection: Binding { shown } set: { selection = $0 }) {
                    ForEach(library.handles) { page($0).tag($0.id) }
                }
                .tabViewStyle(.page)
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                .ignoresSafeArea()
                .background(.page)
            }
        }
        .preferredColorScheme(.light)
        .task(id: wanted) {
            if let wanted { await monitor.run(handle: wanted, store: library.store(for: wanted)) }
        }
        .task(id: healthWork) {
            guard !healthWork.isEmpty else { return }
            for handle in library.handles { await HealthLog.save(handle, in: library) }
        }
        .onChange(of: isBusy) { UIApplication.shared.isIdleTimerDisabled = isBusy }
        // The pairing sheet does not offer a handle that iOS already allows, so each allowed handle gets its page.
        .onChange(of: accessories.allowed) { _, allowed in
            do {
                try allowed?.forEach(library.add)
            } catch {
                accessories.added = nil
                cannotSave = true
            }
        }
        .onChange(of: accessories.added) { _, handle in selection = handle ?? selection }
        .sheet(item: $accessories.added) { id in
            if let handle = library[id] { ColorChoice(handle: handle) { try? library.setColor($0, of: id) } }
        }
        .sheet(isPresented: $showsSettings) { SettingsPage(library: library, accessories: accessories) }
        .alert("The Brush Was Not Added", isPresented: $accessories.hasFailed) {} message: {
            Text("Pick up your brush or turn it on, hold it near this device and try again.")
        }
        .alert("The Brush Cannot Be Saved", isPresented: $cannotSave) {} message: {
            Text("Free some storage on this device, then open the app again.")
        }
    }

    private func isAllowed(_ handle: UUID) -> Bool { accessories.allowed?.contains(handle) == true }

    private func page(_ handle: SavedHandle) -> some View {
        let isConnected = handle.id == monitor.handle && monitor.status == .connected
        return withSettingsButton(BrushPage(
            title: library.handles.count > 1 ? handle.shownTitle : nil, color: handle.color,
            reading: isConnected ? monitor.reading : handle.history.reading,
            sessions: handle.history.sessions, connection: connection(of: handle),
            loadedAt: handle.history.loadedAt, loadingProgress: isConnected ? monitor.loadingProgress : nil,
            addBrush: accessories.showPicker
        ))
    }

    /// The page starts below the button, so no text touches it, and scrolls behind it.
    private func withSettingsButton(_ page: some View) -> some View {
        page.safeAreaInset(edge: .top, alignment: .trailing, spacing: 0) {
            Button("Settings", systemImage: "gearshape") { showsSettings = true }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .tint(.fresh)
                .padding(.trailing)
        }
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
