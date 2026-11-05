import SwiftUI

/// The keys of the Floating Glass Settings controls once they have keyboard focus (piece E4): Space flips a switch;
/// the arrow keys move a segmented control's selection one option back (← ↑) or forward (→ ↓), stopping at the ends
/// as `NSSegmentedControl` does. Pure (`SettingsControlKeysTests`).
enum SettingsControlKeys {
    enum Step: Sendable, Equatable {
        case previous, next
    }

    /// The keys a switch handles.
    static let switchKeys: Set<KeyEquivalent> = [.space]
    /// The keys a segmented control handles.
    static let segmentedKeys: Set<KeyEquivalent> = [.leftArrow, .rightArrow, .upArrow, .downArrow]

    /// The step an arrow key makes in a segmented control; `nil` for any other key.
    static func step(for key: KeyEquivalent) -> Step? {
        switch key {
        case .leftArrow, .upArrow: .previous
        case .rightArrow, .downArrow: .next
        default: nil
        }
    }

    /// The option one `step` from `current` in `options`; `current` itself at an end, or when it is not an option.
    static func option<Value: Equatable>(from current: Value, in options: [Value], step: Step) -> Value {
        guard let index = options.firstIndex(of: current) else {
            return current
        }
        let target = step == .next ? index + 1 : index - 1
        return options.indices.contains(target) ? options[target] : current
    }
}
