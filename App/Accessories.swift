import AccessorySetupKit
import BrushKit
import SwiftUI

/// The handles that the user allowed in Apple's pairing sheet. The sheet replaces the Bluetooth question.
@MainActor
@Observable
final class Accessories {
    /// Nil until iOS has answered. Bluetooth starts only when this holds a handle, or else it never gets ready.
    private(set) var allowed: Set<UUID>?
    /// The handle that the user just added.
    var added: UUID?
    var hasFailed = false

    private let session = ASAccessorySession()
    private var picked: UUID?

    init() {
        session.activate(on: .main) { [weak self] event in
            let type = event.eventType, handle = event.accessory?.bluetoothIdentifier
            MainActor.assumeIsolated { self?.receive(type, handle) }
        }
    }

    private func receive(_ type: ASAccessoryEventType, _ handle: UUID?) {
        switch type {
        case .activated, .accessoryRemoved, .accessoryChanged: break
        case .accessoryAdded:
            // Bluetooth starts only after the sheet has closed.
            picked = handle
            return
        case .pickerDidDismiss:
            added = picked
            picked = nil
        default: return
        }
        allowed = Set(session.accessories.compactMap(\.bluetoothIdentifier))
    }

    /// Takes the permission for a handle back. Returns false when iOS or the user keeps it.
    func remove(_ handle: UUID) async -> Bool {
        guard let accessory = session.accessories.first(where: { $0.bluetoothIdentifier == handle }) else { return true }
        return await (try? session.removeAccessory(accessory)) != nil
    }

    /// Shows the sheet with all handles that are awake.
    func showPicker() {
        // Each value must also be in Info.plist, or the app crashes.
        let descriptor = ASDiscoveryDescriptor()
        descriptor.bluetoothServiceUUID = BrushLink.advertisedService
        descriptor.bluetoothNameSubstring = "Sonicare"
        let item = ASPickerDisplayItem(
            name: String(localized: "Toothbrush"), productImage: UIImage(resource: .toothbrush), descriptor: descriptor
        )
        Task {
            do {
                try await session.showPicker(for: [item])
            } catch ASError.userCancelled, ASError.pickerAlreadyActive {
                // The user closed the sheet, or tapped the button twice.
            } catch {
                hasFailed = true
            }
        }
    }
}
