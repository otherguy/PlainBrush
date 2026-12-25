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
                    Button("Add Another Brush") {
                        // The color choice for the new brush cannot open above this sheet.
                        dismiss()
                        addBrush()
                    }
                }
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
}
