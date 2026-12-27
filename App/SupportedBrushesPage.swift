import BrushKit
import SwiftUI

/// Which brushes work with this version, and the way to report another one.
struct SupportedBrushesPage: View {
    let library: Library
    let accessories: Accessories

    @Environment(\.locale) private var locale

    var body: some View {
        Form {
            Section {
                row("DiamondClean 9000", "HX991X")
            } header: {
                secondary("Tested")
            } footer: {
                secondary("The model number is on the bottom of the brush.")
            }
            Section {
                row("DiamondClean Smart", "HX992X, HX993X")
                row("ExpertClean", "HX960X, HX961X, HX962X, HX969X, HX97XX")
                row("Prestige 9900", "HX999X")
                row("Sonicare for Kids", "HX63XX", note: Text("Battery and timer only"))
                row(
                    "Oral-B iO Series 9, 10",
                    note: Text("Newer handles only. The app can load only the last brushing, so open it after each one.")
                )
            } header: {
                secondary("Should work")
            } footer: {
                secondary("Nobody has tested these brushes with the app yet. Tell the developer if yours works.")
            }
            Section {
                row("Sonicare 6500, 7100", "HX74XX")
                row("Sonicare for Kids", "HX66XX")
                row("Next-Generation Prestige", "HX98XX")
                row("Other Oral-B, Oclean, Laifen")
            } header: {
                secondary("Not supported yet")
            } footer: {
                secondary("More brushes are planned. A report from your brush helps to add it.")
            }
            Section {
                NavigationLink("Report a Brush") { ReportPage(library: library, accessories: accessories) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(.page)
        .navigationTitle(LocalizedStringResource("Supported Brushes").string(in: locale))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ name: String, _ models: String? = nil, note: Text? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: name).inEnglish.foregroundStyle(.ink)
            Group {
                if let models { Text(verbatim: models) }
                note
            }
            .font(.footnote)
            .foregroundStyle(.secondaryInk)
        }
        .accessibilityElement(children: .combine)
    }

    private func secondary(_ text: LocalizedStringKey) -> some View { Text(text).foregroundStyle(.secondaryInk) }
}

#Preview {
    NavigationStack {
        SupportedBrushesPage(library: Library(file: .temporaryDirectory.appending(path: "Preview.json")), accessories: Accessories())
    }
}
