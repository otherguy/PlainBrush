import BrushKit
import SwiftUI

struct SettingsPage: View {
    let library: Library
    let addBrush: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ForEach(library.handles) { handle in
                    Section {
                        LabeledContent("Color") {
                            HandleColorPicker(color: handle.color) { try? library.setColor($0, of: handle.id) }
                        }
                    } header: {
                        handle.history.reading.model?.family.name.map { Text(verbatim: $0) } ?? Text("Your Brush")
                    }
                }
                Section {
                    Button(library.handles.isEmpty ? "Add Your Brush" : "Add Another Brush") {
                        // The color choice for the new brush cannot open above this sheet.
                        dismiss()
                        addBrush()
                    }
                }
                about
            }
            .scrollContentBackground(.hidden)
            .background(.page)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", role: .confirm) { dismiss() } }
            }
        }
        .tint(.fresh)
    }

    private var about: some View {
        Section {
            LabeledContent("Version") {
                Text(verbatim: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
            }
            Link("Privacy Policy", destination: Self.project.appending(path: "blob/main/PRIVACY.md"))
            Link("Source Code", destination: Self.project)
            Link("Licenses", destination: Self.project.appending(path: "blob/main/NOTICES.md"))
        } header: {
            Text("About")
        } footer: {
            Text("""
            Plain Brush is an independent project. It is not affiliated with Philips. Philips and Sonicare are trademarks of \
            Koninklijke Philips N.V.
            """)
        }
    }

    private static let project = URL(string: "https://github.com/otherguy/PlainBrush")!
}
