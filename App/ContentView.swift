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
    @State private var showsSupportedBrushes = false
    @State private var cannotSave = false
    @AppStorage("savesToHealth") private var savesToHealth = false
    @Environment(\.scenePhase) private var scenePhase

    /// The page on the screen. At the start this is the first handle that the app can connect to.
    private var shown: UUID? {
        let ids = library.handles.map(\.id)
        return ids.first { $0 == selection } ?? ids.first(where: accessories.allows) ?? ids.first
    }

    /// The handle to connect to. The app is not connected in the background, and a report needs the connection for itself.
    private var wanted: UUID? {
        scenePhase == .background || accessories.isReporting ? nil : shown.flatMap { accessories.allows($0) ? $0 : nil }
    }

    /// Changes when there are sessions to write to Apple Health. An app in the foreground can always write there.
    private var healthWork: [Int] {
        savesToHealth && scenePhase == .active ? library.handles.map(\.sessionsForHealth.count) : []
    }

    /// The screen stays on during these, because the background ends the connection.
    private var isBusy: Bool { monitor.reading.isBrushing || monitor.loadingProgress != nil || accessories.isReporting }

    var body: some View {
        @Bindable var accessories = accessories
        NavigationStack {
            pages
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Settings", systemImage: "gearshape") { showsSettings = true }.tint(.fresh)
                    }
                }
        }
        .task(id: wanted) {
            guard let wanted, let brand = accessories.allowed?[wanted] else { return }
            await monitor.run(handle: wanted, of: brand, store: library.store(for: wanted))
        }
        .task(id: healthWork) {
            guard !healthWork.isEmpty else { return }
            for handle in library.handles { await HealthLog.save(handle, in: library) }
        }
        .onChange(of: isBusy) { UIApplication.shared.isIdleTimerDisabled = isBusy }
        .modifier(ReviewRequest(lastBrushing: library.lastBrushing, isQuiet: scenePhase == .active && !isBusy))
        // The pairing sheet does not offer a handle that iOS already allows, so each allowed handle gets its page.
        .onChange(of: accessories.allowed) { _, allowed in
            do {
                try allowed?.forEach { try library.add($0.key, of: $0.value) }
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
        .sheet(isPresented: $showsSupportedBrushes) {
            NavigationStack {
                SupportedBrushesPage(library: library, accessories: accessories)
                    .toolbar {
                        DoneButton { showsSupportedBrushes = false }
                    }
            }
            .tint(.fresh)
        }
        .alert("The Brush Was Not Added", isPresented: $accessories.hasFailed) {} message: {
            Text("Pick up your brush or turn it on, hold it near this device and try again.")
        }
        .alert("The Brush Cannot Be Saved", isPresented: $cannotSave) {} message: {
            Text("Free some storage on this device, then open the app again.")
        }
    }

    @ViewBuilder private var pages: some View {
        if library.handles.count > 1 {
            Pager(handles: library.handles, shown: Binding { shown } set: { selection = $0 }, page: page).background(.page)
        } else if let handle = library.handles.first {
            page(handle)
        } else if showsDemo {
            BrushPage(DemoBrush(), addBrush: accessories.showPicker)
        } else {
            StartPage(addBrush: accessories.showPicker) { showsDemo = true } showSupportedBrushes: { showsSupportedBrushes = true }
        }
    }

    private func page(_ handle: SavedHandle) -> BrushPage {
        let isConnected = handle.id == monitor.handle && monitor.status == .connected
        return BrushPage(
            title: library.handles.count > 1 ? handle.shownTitle : nil, color: handle.color,
            reading: isConnected ? monitor.reading : handle.history.reading,
            sessions: handle.history.sessions, connection: connection(of: handle),
            loadedAt: handle.history.loadedAt, loadingProgress: isConnected ? monitor.loadingProgress : nil,
            addBrush: accessories.showPicker
        )
    }

    private func connection(of handle: SavedHandle) -> BrushPage.Connection {
        if accessories.allowed != nil, !accessories.allows(handle.id) { return .notAllowed }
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

extension BrushPage {
    init(_ demo: DemoBrush, addBrush: @escaping () -> Void) {
        self.init(color: .purple, reading: demo.reading, sessions: demo.sessions, connection: .demo, addBrush: addBrush)
    }
}

/// The pages of several handles side by side. This is not a tab view, because that does not let its pages scroll behind a
/// toolbar.
private struct Pager: View {
    let handles: [SavedHandle]
    /// The app connects to the handle of this page, so this changes only when the pages stand still.
    @Binding var shown: UUID?
    let page: (SavedHandle) -> BrushPage

    /// The page that is nearest while the pages move, or to which a tap on the dots moves them.
    @State private var passing: UUID?
    @State private var isMoving = false
    /// The first 3D brush shows sooner when the others start after it.
    @State private var showsAll = false
    @Environment(\.horizontalSizeClass) private var widthClass

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets, size = geometry.size
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    // Some screens have the toolbar at a side. The next page starts behind it. In a lazy stack, the 3D brush of the first
                    // page does not draw.
                    HStack(spacing: insets.leading + insets.trailing) {
                        ForEach(handles) { handle in
                            Group {
                                if showsAll || handle.id == shown {
                                    page(handle)
                                } else {
                                    Color.clear
                                }
                            }
                            .containerRelativeFrame(.horizontal)
                            .accessibilityHidden(handle.id != shown)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
                .scrollPosition(id: Binding { passing ?? shown } set: { id in
                    // Without a movement, the layout changed, for example because the phone folds. That is no choice of the user.
                    if isMoving, let id { passing = id }
                })
                .onScrollPhaseChange { _, phase in
                    isMoving = phase.isScrolling
                    if !isMoving { settle(proxy) }
                }
                .scrollIndicators(.hidden, axes: .horizontal)
                // The stack does not stay on its page when the width changes, for example because the phone folds, or when the user
                // removes a handle.
                .onChange(of: size) { settle(proxy) }
                .onChange(of: handles.map(\.id)) { settle(proxy) }
            }
            .safeAreaInset(edge: .bottom, alignment: .leading, spacing: 0) {
                // Between the streak and the home indicator. With two columns side by side, the dots are below the first one,
                // because the middle of the screen can be the fold.
                PageDots(ids: handles.map(\.id), current: passing ?? shown) { id in withAnimation { passing = id } }
                    .fixedSize()
                    // Close to the home indicator, so that they do not cover the streak on a small screen.
                    .offset(y: min(20, insets.bottom))
                    .frame(width: widthClass.hasTwoColumns && size.width > size.height ? size.width / 2 : size.width)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1))
            showsAll = true
        }
    }

    /// Ends a movement between two pages. The page on the screen is then the one of the handle to connect to.
    private func settle(_ proxy: ScrollViewProxy) {
        let page = passing ?? shown
        if passing != nil { shown = passing }
        passing = nil
        if let page { proxy.scrollTo(page, anchor: .center) }
    }
}

/// One dot for each page.
private struct PageDots: UIViewRepresentable {
    let ids: [UUID]
    let current: UUID?
    let show: (UUID) -> Void

    func makeUIView(context _: Context) -> UIPageControl {
        let dots = UIPageControl()
        dots.backgroundStyle = .prominent
        dots.currentPageIndicatorTintColor = UIColor(.fresh)
        dots.pageIndicatorTintColor = UIColor(.used)
        return dots
    }

    func updateUIView(_ dots: UIPageControl, context _: Context) {
        dots.numberOfPages = ids.count
        dots.currentPage = current.flatMap(ids.firstIndex) ?? 0
        // An action with the same identifier replaces the last one, so it always has the current pages.
        let action = UIAction(identifier: UIAction.Identifier("show")) { [unowned dots] _ in show(ids[dots.currentPage]) }
        dots.addAction(action, for: .valueChanged)
    }
}

extension UUID: @retroactive Identifiable {
    public var id: UUID { self }
}
