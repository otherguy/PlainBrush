import BrushKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsPage: View {
    let library: Library
    let accessories: Accessories

    @AppStorage("savesToHealth") private var savesToHealth = false
    @State private var isHealthDenied = false
    @ScaledMetric private var iconSize = 22
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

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
                    NavigationLink("Supported Brushes") { SupportedBrushesPage(library: library, accessories: accessories) }
                }
                if !library.handles.isEmpty { health }
                Section { LanguagePicker() }
                if !library.handles.isEmpty { export }
                about
            }
            // Without a width, a form gives the icons a much wider column than they need.
            .labelReservedIconWidth(iconSize)
            .labelIconToTitleSpacing(10)
            .scrollContentBackground(.hidden)
            .background(.page)
            // As a string, because a title from a key keeps its language when the user picks another one on this page.
            .navigationTitle(LocalizedStringResource("Settings").string(in: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                DoneButton { dismiss() }
            }
        }
        .tint(.fresh)
    }

    private var health: some View {
        Section {
            Toggle("Save Sessions", isOn: Binding { savesToHealth } set: { isOn in
                guard isOn else { return savesToHealth = false }
                // The switch turns on after the answer of the user, because the app then writes the sessions at once.
                Task {
                    savesToHealth = await HealthLog.authorize()
                    isHealthDenied = !savesToHealth
                }
            })
            .tint(.freshFill)
            // The user can take the permission back in the settings of iOS.
            .onAppear { if savesToHealth, !HealthLog.isAllowed { savesToHealth = false } }
            .alert("Apple Health Is Not Allowed", isPresented: $isHealthDenied) {} message: {
                Text("Allow Plain Brush to write data in the Health section of the Settings app.")
            }
        } header: {
            Text("Apple Health").foregroundStyle(.secondaryInk)
        } footer: {
            Text("The app writes the time of each brushing to Apple Health and reads nothing from it.")
                .foregroundStyle(.secondaryInk)
        }
    }

    private var export: some View {
        Section {
            ShareLink("Export Sessions", item: SessionTable(text: library.table()), preview: SharePreview(Text(verbatim: "Plain Brush.csv")))
        } footer: {
            Text("The export is a CSV file with all sessions.").foregroundStyle(.secondaryInk)
        }
    }

    private var about: some View {
        Section {
            LabeledContent("Version") {
                Text(verbatim: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "").foregroundStyle(.secondaryInk)
            }
            Link("Privacy Policy", destination: Self.privacyPolicy)
            Link(destination: Self.project) {
                Label {
                    Text("Star on GitHub")
                } icon: {
                    Image(.gitHub)
                        .resizable()
                        .frame(width: iconSize, height: iconSize)
                        // Without the type, this is the tint of the link.
                        .foregroundStyle(Color.primary)
                }
            }
            Link("Licenses", destination: Self.project.appending(path: "blob/main/NOTICES.md"))
        } header: {
            Text("About").foregroundStyle(.secondaryInk)
        } footer: {
            Text("""
            Plain Brush is an independent project. It is not affiliated with Philips or Procter & Gamble. Philips and Sonicare are \
            trademarks of Koninklijke Philips N.V. Oral-B is a brand of Procter & Gamble.
            """)
            .foregroundStyle(.secondaryInk)
        }
    }

    private static let project = URL(string: "https://github.com/otherguy/PlainBrush")!
    private static let privacyPolicy = URL(string: "https://otherguy.github.io/PlainBrush/privacy")!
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

    var body: some View {
        Section {
            LabeledContent("Name") {
                TextField(
                    "Name", text: $name, prompt: handle.modelTitle.foregroundStyle(.secondaryInk)
                )
                .multilineTextAlignment(.trailing)
                .submitLabel(.done)
                .focused($isEditing)
                .onChange(of: isEditing) { if !isEditing { saveName() } }
                .onDisappear(perform: saveName)
                // A handle that the app knows again brings its name along.
                .onChange(of: handle.name, initial: true) { if !isEditing { name = handle.name ?? "" } }
            }
            VStack(alignment: .leading) {
                // The name of the color, for everyone who cannot tell the buttons apart.
                LabeledContent("Color") { Text(handle.color.name).foregroundStyle(.secondaryInk) }
                HandleColorPicker(handle: handle) { try? library.setColor($0, of: handle.id) }
            }
            Button("Remove Brush", role: .destructive) { asksForRemoval = true }
                .foregroundStyle(.destructive)
                // With several brushes, VoiceOver says which one this removes.
                .accessibilityValue(handle.shownTitle)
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
            handle.shownTitle.foregroundStyle(.secondaryInk)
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
