import BrushKit
import SwiftUI

/// Reads what a brush sends, shows it as text, and lets the user send it to the developer.
struct ReportPage: View {
    let library: Library
    let accessories: Accessories

    @State private var link = BrushLink()
    /// The brush that the app reads, or that the report on the page is about.
    @State private var brush: UUID?
    @State private var stage: BrushRecording.Stage?
    @State private var report: Report?
    @State private var hasNoMailApp = false
    @State private var hasFailed = false
    @State private var advice: LocalizedStringResource = Self.wakeUp
    @State private var cannotRemove = false
    @Environment(\.locale) private var locale

    private static let keepAwake: LocalizedStringResource = "Pick up the brush and keep it moving, so that it stays awake. This takes about a minute."
    private static let wakeUp: LocalizedStringResource = "Pick up your brush or turn it on, hold it near this device and try again."

    var body: some View {
        Form {
            if let stage {
                progress(stage)
            } else if let report {
                result(report)
            } else {
                choice
            }
        }
        .scrollContentBackground(.hidden)
        .background(.page)
        .navigationTitle(LocalizedStringResource("Report a Brush").string(in: locale))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: accessories.pickedForReport) { _, picked in
            guard let picked else { return }
            accessories.pickedForReport = nil
            brush = picked
        }
        // The page ends the recording when it closes.
        .task(id: brush) {
            if let brush, report == nil { await record(brush) }
        }
        // The user of VoiceOver must hear when to move the brush and when to turn it on.
        .onChange(of: stage) {
            let news: LocalizedStringResource? = switch stage {
            case .searching: Self.keepAwake
            // An announcement here would cut off the one before.
            case .reading: nil
            case .listening: text(of: .listening)
            case nil: report == nil ? nil : "The report is ready"
            }
            news?.announce(in: locale)
        }
        .alert("The Brush Did Not Answer", isPresented: $hasFailed) {} message: {
            Text(advice)
        }
        .alert("The Brush Was Not Removed", isPresented: $cannotRemove) {} message: { Text("Try again in a moment.") }
    }

    private func record(_ brush: UUID) async {
        accessories.isReporting = true
        defer {
            accessories.isReporting = false
            stage = nil
        }
        do {
            let recording = try await BrushRecording.record(brush, over: link) { stage = $0 }
            report = Report(about: recording, software: Report.software)
        } catch {
            if !(error is CancellationError) { fail(error) }
            self.brush = nil
        }
    }

    private func fail(_ error: (any Error)? = nil) {
        advice = switch error as? BrushError {
        case .bluetoothOff: "Turn on Bluetooth to connect to your brush"
        case .unsupported: "This device has no Bluetooth"
        case .notAllowed: "iOS no longer allows this brush. Add it again."
        default: Self.wakeUp
        }
        hasFailed = true
    }

    private func remove(_ brush: UUID) {
        Task { cannotRemove = await !accessories.remove(brush) }
    }

    // MARK: Steps

    @ViewBuilder private var choice: some View {
        let handles = library.handles.filter { accessories.allows($0.id) }
        Section {
            Text("The app reads what your brush sends over Bluetooth, and changes nothing on it. Then you read the text and choose how to send it.")
                .foregroundStyle(.ink)
        }
        Section {
            Button("Find a Brush") { Task { if await !accessories.showPickerForReport() { fail() } } }
        } footer: {
            Text("This finds brushes of Philips Sonicare, Oral-B, Oclean and Laifen that are not paired yet. Turn the brush on or pick it up, and hold it near this device. Close the app of its brand first.")
                .foregroundStyle(.secondaryInk)
        }
        // The pairing sheet does not list a brush that iOS already allows.
        if !handles.isEmpty || !accessories.onlyForReports.isEmpty {
            Section {
                ForEach(handles) { handle in
                    Button { brush = handle.id } label: { handle.shownTitle }
                }
                ForEach(accessories.onlyForReports.sorted { $0.value < $1.value }, id: \.key) { id, name in
                    Button { brush = id } label: { Text(verbatim: name) }
                        .swipeActions { Button("Remove Brush", role: .destructive) { remove(id) }.tint(.destructiveFill) }
                }
            } header: {
                Text("Your Paired Brushes").foregroundStyle(.secondaryInk)
            }
        }
    }

    private func progress(_ stage: BrushRecording.Stage) -> some View {
        Section {
            HStack(spacing: 12) {
                ProgressView()
                Text(text(of: stage))
            }
            .foregroundStyle(.ink)
            .accessibilityElement(children: .combine)
            Button("Cancel", role: .cancel) { brush = nil }
        } footer: {
            Text(Self.keepAwake).foregroundStyle(.secondaryInk)
        }
    }

    private func text(of stage: BrushRecording.Stage) -> LocalizedStringResource {
        switch stage {
        case .searching: "Searching for the brush"
        case .reading: "Reading the brush"
        case .listening: "Turn the brush on for a few seconds"
        }
    }

    @ViewBuilder private func result(_ report: Report) -> some View {
        if report.hasLastBrushing {
            Section {
                Toggle("Include Last Brushing", isOn: Binding { report.includesLastBrushing } set: { self.report?.includesLastBrushing = $0 })
                    .tint(.freshFill)
            } footer: {
                Text("The email then also has the date and the details of your last brushing, and the clock of the brush. This helps to find errors. The copy for GitHub never has a date, because an issue there is public.")
                    .foregroundStyle(.secondaryInk)
            }
        }
        Section {
            ReportButtons(report: report, hasNoMailApp: $hasNoMailApp)
        } footer: {
            Text("Only the developer gets the email. An issue on GitHub is public: paste the copied report into the form there.")
                .foregroundStyle(.secondaryInk)
        }
        .noMailAppAlert(for: report, isPresented: $hasNoMailApp)
        Section {
            Text(verbatim: report.data)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(.ink)
                .textSelection(.enabled)
        } header: {
            Text("Report").foregroundStyle(.secondaryInk)
        } footer: {
            Text(
                report.hasLastBrushing && report.includesLastBrushing
                    ? "The app leaves out the serial number and the Bluetooth address that it recognizes. Read the text before you send it."
                    : "The app leaves out the serial number, the Bluetooth address and the brushing sessions that it recognizes. Read the text before you send it."
            )
            .foregroundStyle(.secondaryInk)
        }
        Section {
            Button("Report Another Brush") {
                self.report = nil
                brush = nil
            }
            if let brush, accessories.onlyForReports[brush] != nil {
                Button("Remove Brush", role: .destructive) { remove(brush) }.foregroundStyle(.destructive)
            }
        }
    }
}
