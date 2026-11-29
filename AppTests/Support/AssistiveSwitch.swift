import Observation

/// Whether an assistive app has connected yet, for `LateAccessibilityRoot` (AXSLOT).
@MainActor
@Observable
final class AssistiveSwitch {
    var isOn = false
}
