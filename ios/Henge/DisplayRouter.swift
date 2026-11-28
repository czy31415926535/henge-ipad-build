import SwiftUI
import QuartzCore

/// Owned by SessionView, and shared with its display accessory. Only one layer
/// receives frames; the phone's input views stay alive when the monitor takes over.
@MainActor
final class DisplayRouter: ObservableObject {
    @Published private(set) var isExternal = false

    private var targets = DisplayTargetSelection()
    private var layers: [UUID: CAMetalLayer] = [:]
    private var selected: UUID?
    private var deviceVisible = true

    func connect(_ id: UUID, layer: CAMetalLayer, role: DisplayTargetSelection.Role) {
        layers[id] = layer
        targets.connect(id, role: role)
        updateTarget()
    }

    func disconnect(_ id: UUID) {
        targets.disconnect(id)
        updateTarget()
        layers.removeValue(forKey: id)
    }

    /// Re-present the latest frame after layout or a return from the background,
    /// even when macOS is idle and isn't submitting another frame.
    func refresh(_ id: UUID? = nil) {
        guard id == nil || id == selected else { return }
        sendTarget()
    }
    /// UIKit's local drawable may be unavailable in the background. An external
    /// session remains on its own surface until that surface disconnects.
    func setDeviceVisible(_ visible: Bool) {
        guard visible || deviceVisible else { return }
        deviceVisible = visible
        if visible || !isExternal { sendTarget() }
    }

    private func updateTarget() {
        let next = targets.selected
        if next != selected {
            selected = next
            sendTarget()
        }
        if isExternal != targets.isExternal { isExternal = targets.isExternal }
    }

    private func sendTarget() {
        let layer = (deviceVisible || targets.isExternal) ? selected.flatMap { layers[$0] } : nil
        henge_vm_set_display_layer(layer.map { Unmanaged.passUnretained($0).toOpaque() })
    }
}
