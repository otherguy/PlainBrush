import BrushKit
import SwiftUI
import WatchKit

/// The live values of the handle that is awake near the watch. The watch stores nothing: the phone loads the sessions
/// from the memory of the handle.
struct WatchPage: View {
    @State private var monitor = BrushMonitor(link: BrushLink())
    /// Keeps the app running while the wrist is down. watchOS ends it after ten minutes, or when the user leaves the app.
    @State private var runtime: WKExtendedRuntimeSession?
    @State private var demoStart: Date?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if isConnected {
                LiveValues(reading: monitor.reading)
            } else {
                NavigationStack {
                    Hint(status: monitor.status) { demoStart = .now }
                        // A page of its own, so that the user can go back. A longer title does not fit next to the button.
                        .navigationDestination(item: $demoStart) { DemoValues(start: $0).navigationTitle("Demo") }
                }
            }
        }
        .task(id: scenePhase == .background) {
            if scenePhase != .background { await monitor.run(handle: nil, store: nil) }
        }
        .task { await tapWhenPressureIsTooHigh() }
        .task(id: [isConnected, scenePhase == .active]) {
            if isConnected { demoStart = nil }
            await keepRunning()
            // A connection can drop for a moment, but a handle that stays away sleeps.
            guard !isConnected else { return }
            try? await Task.sleep(for: .seconds(120))
            if !Task.isCancelled { runtime?.invalidate() }
        }
        .task(id: demoStart) {
            // The brushing of the demo, and then half a minute with the other values.
            try? await Task.sleep(for: .seconds(150))
            if !Task.isCancelled { demoStart = nil }
        }
    }

    private var isConnected: Bool { monitor.status == .connected }

    /// watchOS allows the start only while the app is active.
    private func keepRunning() async {
        guard scenePhase == .active else { return }
        if let runtime, runtime.state == .running {
            // A session that is too short for a whole brushing makes room for a new one.
            guard isConnected, let end = runtime.expirationDate, end.timeIntervalSinceNow < 240 else { return }
            runtime.invalidate()
            while runtime.state == .running, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
        }
        runtime = WKExtendedRuntimeSession()
        runtime?.start()
    }

    /// Looks at the monitor and not at a view, because views do not update while the screen is off.
    private func tapWhenPressureIsTooHigh() async {
        var wasTooHigh = false
        for await isTooHigh in Observations({ monitor.reading.pressure?.isTooHigh == true }) {
            if isTooHigh, !wasTooHigh { WKInterfaceDevice.current().play(.notification) }
            wasTooHigh = isTooHigh
        }
    }
}

/// The timer during a brushing, or else the values of the handle.
private struct LiveValues: View {
    let reading: HandleReading

    var body: some View {
        if reading.isBrushing {
            // A second line of large text would leave no room for the time in the ring.
            RoutineRing(reading: reading, lineWidth: 9)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        } else {
            ScrollView { HandleValues(reading: reading, showsHead: true).padding(.horizontal) }
        }
    }
}

/// A brushing of two minutes without a handle.
private struct DemoValues: View {
    let start: Date

    var body: some View {
        TimelineView(.periodic(from: start, by: 1)) { timeline in
            let elapsed = Int(timeline.date.timeIntervalSince(start).rounded())
            LiveValues(
                reading: DemoBrush(elapsed: elapsed < 120 ? elapsed : nil, hasTooMuchPressure: (12 ..< 16).contains(elapsed % 40)).reading
            )
        }
    }
}

/// What the user can do to get a connection.
private struct Hint: View {
    let status: BrushMonitor.Status
    let showDemo: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                label
                    .labelStyle(.titleAndIcon)
                    .font(.headline)
                    .foregroundStyle(.ink)
                Button("Try a Demo Brush", action: showDemo)
                    .tint(.fresh)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal)
        }
    }

    private var label: Label<Text, Image> {
        switch status {
        case .idle, .searching, .connected: Label("Pick up your brush to connect", systemImage: "antenna.radiowaves.left.and.right")
        case .bluetoothOff: Label("Turn on Bluetooth to connect to your brush", systemImage: "exclamationmark.triangle.fill")
        case .notAllowed: Label("Allow Bluetooth for Plain Brush in the Settings app", systemImage: "exclamationmark.triangle.fill")
        case .unsupported: Label("This device has no Bluetooth", systemImage: "exclamationmark.triangle.fill")
        }
    }
}

#Preview("Values") { LiveValues(reading: DemoBrush().reading) }
#Preview("No head") { LiveValues(reading: DemoBrush(ringID: nil, battery: 9).reading) }
#Preview("Brushing") { LiveValues(reading: DemoBrush(elapsed: 47).reading) }
#Preview("Too much pressure") { LiveValues(reading: DemoBrush(elapsed: 95, hasTooMuchPressure: true).reading) }
#Preview("Hint") { Hint(status: .searching) {} }
