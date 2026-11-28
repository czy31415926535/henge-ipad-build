import SwiftUI
import UIKit

/// Captures physical touch samples for the opted-in guest drawing page.
struct TouchBridgeSurface: UIViewRepresentable {
    func makeUIView(context: Context) -> Surface {
        hv_share_touch_reset()
        return Surface()
    }

    func updateUIView(_ view: Surface, context: Context) {}

    static func dismantleUIView(_ view: Surface, coordinator: ()) {
        hv_share_touch_reset()
    }

    final class Surface: UIView {
        private var contacts: [ObjectIdentifier: Int32] = [:]

        init() {
            super.init(frame: .zero)
            isMultipleTouchEnabled = true
            backgroundColor = .clear
        }

        required init?(coder: NSCoder) { fatalError("made in code") }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches where touch.type == .direct || touch.type == .pencil {
                let key = ObjectIdentifier(touch)
                if contacts[key] != nil { continue }
                guard let number = (1...10).first(where: { !contacts.values.contains(Int32($0)) }) else { break }
                let id = Int32(number)
                contacts[key] = id
                send(touch, id: id, phase: 0)
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            forward(touches, phase: 1)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            forward(touches, phase: 2)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            forward(touches, phase: 3)
        }

        private func forward(_ touches: Set<UITouch>, phase: Int32) {
            for touch in touches {
                let key = ObjectIdentifier(touch)
                guard let id = contacts[key] else { continue }
                send(touch, id: id, phase: phase)
                if phase >= 2 { contacts.removeValue(forKey: key) }
            }
        }

        private func send(_ touch: UITouch, id: Int32, phase: Int32) {
            let point = touch.location(in: self)
            let pressure = touch.maximumPossibleForce > 0 ? touch.force / touch.maximumPossibleForce : 0
            hv_share_touch_sample(id, phase, units(point.x / max(bounds.width, 1), 10_000),
                                  units(point.y / max(bounds.height, 1), 10_000),
                                  units(pressure, 1024), touch.type == .pencil ? 1 : 0)
        }

        private func units(_ value: CGFloat, _ scale: CGFloat) -> Int32 {
            guard value.isFinite else { return 0 }
            return Int32((min(max(value, 0), 1) * scale).rounded())
        }
    }
}
