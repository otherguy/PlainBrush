import BrushKit
import SwiftUI

extension Report {
    /// The app and the system, for the developer.
    @MainActor static var software: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = ["CFBundleShortVersionString", "CFBundleVersion"].map { info[$0] as? String ?? "" }
        return "Plain Brush \(version[0]) (\(version[1])), \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
    }
}

/// The ways to send a report, for an alert or a form.
struct ReportButtons: View {
    let report: Report
    @Binding var hasNoMailApp: Bool

    @Environment(\.openURL) private var openURL

    var body: some View {
        Button("Write Email") {
            openURL(report.mailURL) { isOpen in hasNoMailApp = !isOpen }
        }
        .keyboardShortcut(.defaultAction)
        Button("Copy and Open GitHub") {
            UIPasteboard.general.string = report.publicData
            openURL(report.issueURL)
        }
    }
}

extension View {
    /// Offers the text of the email to people without a mail app.
    func noMailAppAlert(for report: Report, isPresented: Binding<Bool>) -> some View {
        alert("No Mail App", isPresented: isPresented) {
            Button("Copy Text") { UIPasteboard.general.string = report.copy }
                .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Copy the text and send it to \(Report.address).")
        }
    }
}
