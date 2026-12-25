import BrushKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsPage: View {
    let library: Library
    let accessories: Accessories

    @AppStorage("savesToHealth") private var savesToHealth = false
    @State private var isHealthDenied = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ForEach(library.handles) { HandleSection(handle: $0, library: library, accessories: accessories) }
                Section {
                    Button(library.handles.isEmpty ? "Add Your Brush" : "Add Another Brush") {
                        // The color choice for the new brush cannot open above this sheet.
                        dismiss()
                        accessories.showPicker()
                    }
                }
                if !library.handles.isEmpty { data }
                Section { LanguagePicker() }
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

    private var data: some View {
        Section {
            Toggle("Save to Apple Health", isOn: Binding { savesToHealth } set: { isOn in
                guard isOn else { return savesToHealth = false }
                // The switch turns on after the answer of the user, because the app then writes the sessions at once.
                Task {
                    savesToHealth = await HealthLog.authorize()
                    isHealthDenied = !savesToHealth
                }
            })
            // The user can take the permission back in the settings of iOS.
            .onAppear { if savesToHealth, !HealthLog.isAllowed { savesToHealth = false } }
            .alert("Apple Health Is Not Allowed", isPresented: $isHealthDenied) {} message: {
                Text("Allow Plain Brush to write data in the Health section of the Settings app.")
            }
            ShareLink("Export Sessions", item: SessionTable(text: library.table()), preview: SharePreview(Text(verbatim: "Plain Brush.csv")))
        } header: {
            Text("Your Data").foregroundStyle(.secondaryInk)
        } footer: {
            Text("The app writes the time of each brushing to Apple Health and reads nothing from it. The export is a CSV file with all sessions.")
                .foregroundStyle(.secondaryInk)
        }
    }

    private var about: some View {
        Section {
            LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
            NavigationLink("Supported Toothbrushes") { ModelList() }
            Link("Privacy Policy", destination: Self.project.appending(path: "blob/main/PRIVACY.md"))
            Link("Source Code", destination: Self.project)
            Link("Licenses", destination: Self.project.appending(path: "blob/main/NOTICES.md"))
        } header: {
            Text("About").foregroundStyle(.secondaryInk)
        } footer: {
            Text("""
            Plain Brush is an independent project. It is not affiliated with Philips. Philips and Sonicare are trademarks of \
            Koninklijke Philips N.V.
            """)
            .foregroundStyle(.secondaryInk)
        }
    }

    private static let project = URL(string: "https://github.com/otherguy/PlainBrush")!
}

/// The models that the app knows, and which of them are tested.
private struct ModelList: View {
    var body: some View {
        Form {
            Section {
                ForEach(BrushModel.Family.allCases, id: \.self) { family in
                    if let name = family.name {
                        LabeledContent(name) { Text(family.isConfirmed ? "Tested" : "Not tested yet") }
                    }
                }
            } footer: {
                Text("""
                The app knows the other models from reports of other projects. Other Sonicare toothbrushes with Bluetooth can \
                work too, but some values can be missing.
                """)
                .foregroundStyle(.secondaryInk)
            }
        }
        .scrollContentBackground(.hidden)
        .background(.page)
        .navigationTitle("Supported Toothbrushes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The name and the color of one handle, and the button that removes it.
private struct HandleSection: View {
    let handle: SavedHandle
    let library: Library
    let accessories: Accessories

    @State private var name = ""
    @State private var asksForRemoval = false
    @State private var cannotRemove = false
    @FocusState private var isEditing: Bool

    private var model: String? { handle.history.reading.model?.family.name }

    var body: some View {
        Section {
            LabeledContent("Name") {
                TextField("Name", text: $name, prompt: model.map { Text(verbatim: $0) } ?? Text("Your Brush"))
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                    .focused($isEditing)
                    .onChange(of: isEditing) { if !isEditing { saveName() } }
                    .onDisappear(perform: saveName)
                    // A handle that the app knows again brings its name along.
                    .onChange(of: handle.name, initial: true) { if !isEditing { name = handle.name ?? "" } }
            }
            VStack(alignment: .leading) {
                Text("Color")
                HandleColorPicker(handle: handle) { try? library.setColor($0, of: handle.id) }
            }
            Button("Remove Brush", role: .destructive) { asksForRemoval = true }
                .foregroundStyle(.red)
                .confirmationDialog("Remove This Brush?", isPresented: $asksForRemoval, titleVisibility: .visible) {
                    Button("Remove Brush", role: .destructive) {
                        Task {
                            let isRemoved = await accessories.remove(handle.id) && (try? library.remove(handle.id)) != nil
                            cannotRemove = !isRemoved
                        }
                    }
                } message: {
                    Text("This deletes its sessions from this device. The brush itself keeps its newest sessions.")
                }
                .alert("The Brush Was Not Removed", isPresented: $cannotRemove) {} message: {
                    Text("Try again in a moment.")
                }
        } header: {
            (handle.title.map { Text(verbatim: $0) } ?? Text("Your Brush")).foregroundStyle(.secondaryInk)
        }
    }

    private func saveName() {
        if name != handle.name ?? "" { try? library.setName(name, of: handle.id) }
    }
}

/// The table of all sessions as a file for the share sheet.
private struct SessionTable: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data($0.text.utf8) }
            .suggestedFileName("Plain Brush.csv")
    }
}
