import AppKit

/// One segment of `SettingsSegmentedControl` as assistive apps see it (SEGAX): a radio button named by its option,
/// whose frame is the segment as drawn. `SettingsSegmentedAccessibilityView` owns it and sets its frame from the drawn
/// items' layout, so a VoiceOver cursor or an accessibility click lands on the segment it names. `NSAccessibilityElement`
/// is not main-actor isolated, but AppKit sends it every accessibility request on the main thread, so the overrides
/// that reach the view or the selection assume the main actor.
final class SettingsSegmentAccessibilityElement: NSAccessibilityElement {
    /// The drawn segment, in the owning view's (flipped) coordinates.
    var frameInView: CGRect = .zero
    var isChosen = false
    var press: @MainActor () -> Void = {}
    weak var owner: NSView?

    override func accessibilityRole() -> NSAccessibility.Role? {
        .radioButton
    }

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityParent() -> Any? {
        owner
    }

    /// The drawn frame in screen coordinates, as the accessibility API reports frames.
    override func accessibilityFrame() -> NSRect {
        let frame = frameInView
        let owner = owner
        return MainActor.assumeIsolated {
            guard let owner, let window = owner.window else {
                return .zero
            }
            return window.convertToScreen(owner.convert(frame, to: nil))
        }
    }

    /// 1 for the chosen segment, 0 for the others, as an AppKit radio button reports it.
    override func accessibilityValue() -> Any? {
        NSNumber(value: isChosen ? 1 : 0)
    }

    override func isAccessibilitySelected() -> Bool {
        isChosen
    }

    override func accessibilityPerformPress() -> Bool {
        let press = press
        MainActor.assumeIsolated { press() }
        return true
    }
}
