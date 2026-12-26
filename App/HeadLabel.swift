import BrushKit
import SwiftUI

/// The letters, the name and the wear of a brush head.
/// For a head that this version does not know, a button offers an e-mail to the developer.
struct HeadLabel: View {
    let head: BrushHead
    let handle: HandleReading

    @Environment(\.openURL) private var openURL
    @State private var asksForMail = false
    @State private var hasNoMailApp = false

    private var mail: UnknownHeadMail {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = ["CFBundleShortVersionString", "CFBundleVersion"].map { info[$0] as? String ?? "" }
        return UnknownHeadMail(
            head: head, on: handle, appVersion: "\(version[0]) (\(version[1]))",
            system: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        )
    }

    var body: some View {
        HStack(spacing: 10) {
            let look = HeadLook(head)
            if !look.letters.isEmpty {
                Text(verbatim: look.letters)
                    .font(.system(.headline, design: .rounded))
                    .fixedSize()
                    .frame(minWidth: 26, minHeight: 26)
                    .padding(6)
                    .foregroundStyle(look.isBlack ? .white : .black)
                    .background(look.isBlack ? .black : .white, in: .rect(cornerRadius: 10))
                    // The name of the head is next to it.
                    .accessibilityHidden(true)
                    .accessibilityIgnoresInvertColors()
            }
            VStack(alignment: .leading, spacing: 2) {
                name.font(.subheadline.weight(.semibold))
                Text("\(head.wear, format: .percent.precision(.fractionLength(0))) worn")
                    .font(.footnote)
                    .foregroundStyle(.secondaryInk)
            }
            .accessibilityElement(children: .combine)
            if head.isUnknown {
                Button { asksForMail = true } label: {
                    Label("Send data about this brush head", systemImage: "info.circle")
                        .labelStyle(.iconOnly)
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .foregroundStyle(.fresh)
            }
        }
        .foregroundStyle(.ink)
        .alert("Help Add This Brush Head?", isPresented: $asksForMail) {
            Button("Write Email") {
                openURL(mail.url) { isOpen in hasNoMailApp = !isOpen }
            }
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Send the data of this head to the developer, so that a later version knows it. You can read and change the email before you send it. It has no serial number.")
        }
        .alert("No Mail App", isPresented: $hasNoMailApp) {
            Button("Copy Text") { UIPasteboard.general.string = mail.copy }
                .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Copy the text and send it to \(UnknownHeadMail.address).")
        }
    }

    private var name: Text {
        if let product = head.product { return Text(verbatim: product.name) }
        return head.isUnknown ? Text("Unknown brush head") : Text("Brush head")
    }
}

#Preview {
    VStack(spacing: 24) {
        ForEach([10, 9, 1, 22, 99], id: \.self) { ringID in
            let handle = DemoBrush(ringID: ringID).reading
            if let head = handle.head { HeadLabel(head: head, handle: handle) }
        }
    }
    .padding()
    .background(.page)
}
