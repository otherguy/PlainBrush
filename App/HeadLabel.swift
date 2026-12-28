import BrushKit
import SwiftUI

/// The letters, the name and the wear of a brush head.
/// For a head that this version does not know, a button offers a report to the developer.
struct HeadLabel: View {
    let head: BrushHead
    let handle: HandleReading

    @Environment(\.colorScheme) private var scheme
    @State private var asksForReport = false
    @State private var hasNoMailApp = false

    private var report: Report { Report(about: head, on: handle, software: Report.software) }

    var body: some View {
        HStack(spacing: 10) {
            let look = HeadLook(head), badge = RoundedRectangle(cornerRadius: 10)
            if !look.letters.isEmpty {
                Text(verbatim: look.letters)
                    .font(.system(.headline, design: .rounded))
                    .fixedSize()
                    .frame(minWidth: 26, minHeight: 26)
                    .padding(6)
                    .foregroundStyle(look.isBlack ? .white : .black)
                    .background(look.isBlack ? .black : .white, in: badge)
                    // A black badge needs an edge on the dark page.
                    .overlay { if look.isBlack, scheme == .dark { badge.strokeBorder(.secondaryInk.opacity(0.5)) } }
                    // The name of the head is next to it.
                    .accessibilityHidden(true)
                    .accessibilityIgnoresInvertColors()
            }
            VStack(alignment: .leading, spacing: 2) {
                name.font(.subheadline.weight(.semibold))
                Int((head.wear * 100).rounded()).percent { Text("\($0) worn") }
                    .font(.footnote)
                    .foregroundStyle(.secondaryInk)
            }
            .accessibilityElement(children: .combine)
            if head.isUnknown {
                Button { asksForReport = true } label: {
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
        .alert("Help Add This Brush Head?", isPresented: $asksForReport) {
            ReportButtons(report: report, hasNoMailApp: $hasNoMailApp)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Send the data of this head to the developer, so that a later version knows it. It has no serial number. An issue on GitHub is public: paste the copied data into the form there.")
        }
        .noMailAppAlert(for: report, isPresented: $hasNoMailApp)
    }

    private var name: Text {
        if let product = head.product { return Text(verbatim: product.name).inEnglish }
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
