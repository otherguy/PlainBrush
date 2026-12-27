import AccessorySetupKit
import BrushKit
import CoreBluetooth
import SwiftUI

/// The handles that the user allowed in Apple's pairing sheet. The sheet replaces the Bluetooth question.
@MainActor
@Observable
final class Accessories {
    /// Nil until iOS has answered. Bluetooth starts only when iOS allows a handle, or else it never gets ready.
    private(set) var allowed: Set<UUID>?
    /// The names of the brushes that the user picked for a report, but that this version cannot show. They get no page.
    private(set) var onlyForReports: [UUID: String] = [:]
    /// The handle that the user just added.
    var added: UUID?
    /// The brush that the user just picked for a report.
    var pickedForReport: UUID?
    /// During a report, the app does not connect to a handle for its page.
    var isReporting = false
    var hasFailed = false

    private let session = ASAccessorySession()
    private var picked: UUID?
    private var picksForReport = false

    init() {
        session.activate(on: .main) { [weak self] event in
            let type = event.eventType, handle = event.accessory?.bluetoothIdentifier
            let service = event.accessory?.descriptor.bluetoothServiceUUID
            MainActor.assumeIsolated { self?.receive(type, handle, service) }
        }
    }

    private func receive(_ type: ASAccessoryEventType, _ handle: UUID?, _ service: CBUUID?) {
        switch type {
        case .activated, .accessoryRemoved, .accessoryChanged: break
        case .accessoryAdded:
            if picksForReport, service != BrushLink.advertisedService, let handle { savedForReports.insert(handle.uuidString) }
            // Bluetooth starts only after the sheet has closed.
            picked = handle
            return
        case .pickerDidDismiss:
            if picksForReport { pickedForReport = picked } else { added = picked }
            picked = nil
        default: return
        }
        let brushes = session.accessories.compactMap { brush in brush.bluetoothIdentifier.map { ($0, brush) } }
        let known = Dictionary(brushes) { first, _ in first }
        // A brush that the user removed leaves nothing behind, and a brush that this version can show gets its page.
        let others = known.filter { $0.value.descriptor.bluetoothServiceUUID != BrushLink.advertisedService }
        savedForReports.formIntersection(others.keys.map(\.uuidString))
        onlyForReports = others.filter { savedForReports.contains($0.key.uuidString) }.mapValues(\.displayName)
        allowed = Set(known.keys).subtracting(onlyForReports.keys)
    }

    func allows(_ handle: UUID) -> Bool { allowed?.contains(handle) == true }

    /// iOS does not say after a restart why the user picked a brush.
    private var savedForReports: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "onlyForReports") ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: "onlyForReports") }
    }

    /// Takes the permission for a handle back. Returns false when iOS or the user keeps it.
    func remove(_ handle: UUID) async -> Bool {
        guard let accessory = session.accessories.first(where: { $0.bluetoothIdentifier == handle }) else { return true }
        return await (try? session.removeAccessory(accessory)) != nil
    }

    /// Shows the sheet with all handles that are awake and that this version can show.
    func showPicker() { Task { hasFailed = await !show([Self.sonicare], forReport: false) } }

    /// Shows the sheet with all brushes that are awake and of a brand that iOS can find for this app. Returns false when it
    /// fails.
    func showPickerForReport() async -> Bool { await show([Self.sonicare] + Self.others, forReport: true) }

    private func show(_ items: [ASPickerDisplayItem], forReport: Bool) async -> Bool {
        picksForReport = forReport
        do {
            try await session.showPicker(for: items)
        } catch ASError.userCancelled, ASError.pickerAlreadyActive {
            // The user closed the sheet, or tapped the button twice.
        } catch {
            return false
        }
        return true
    }

    // MARK: Brushes that iOS can find

    // Each service, name and company must also be in Info.plist, or the app crashes.

    private static var sonicare: ASPickerDisplayItem {
        item(String(localized: "Toothbrush"), image: UIImage(resource: .toothbrush)) {
            $0.bluetoothServiceUUID = BrushLink.advertisedService
            $0.bluetoothNameSubstring = "Sonicare"
        }
    }

    /// `docs/PROTOCOL.md` has the sources of these values.
    private static var others: [ASPickerDisplayItem] {
        let image = UIImage(systemName: "questionmark.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 100))!
            .withTintColor(UIColor(.fresh), renderingMode: .alwaysOriginal)
        return [
            // The newer models use another protocol.
            item("Philips Sonicare", image: image) {
                $0.bluetoothServiceUUID = CBUUID(string: "E50BA3C0-AF04-4564-92AD-FEF019489DE6")
                $0.bluetoothNameSubstring = "Sonicare"
            },
            item("Oral-B", image: image) {
                $0.bluetoothCompanyIdentifier = ASBluetoothCompanyIdentifier(0x00DC)
                // The first byte after the company is the version of the protocol, from 1 to 9.
                $0.bluetoothManufacturerDataBlob = Data([0x00])
                $0.bluetoothManufacturerDataMask = Data([0xF0])
            },
            item("Oclean", image: image) {
                $0.bluetoothServiceUUID = CBUUID(string: "8082CAA8-41A6-4021-91C6-56F9B954CC18")
                $0.bluetoothNameSubstring = "Oclean"
                $0.bluetoothNameSubstringCompareOptions = .caseInsensitive
            },
            item("Laifen", image: image) {
                $0.bluetoothServiceUUID = CBUUID(string: "FF01")
                $0.bluetoothNameSubstring = "LFTB"
            }
        ]
    }

    private static func item(_ name: String, image: UIImage, _ describe: (ASDiscoveryDescriptor) -> Void) -> ASPickerDisplayItem {
        let descriptor = ASDiscoveryDescriptor()
        describe(descriptor)
        return ASPickerDisplayItem(name: name, productImage: image, descriptor: descriptor)
    }
}
