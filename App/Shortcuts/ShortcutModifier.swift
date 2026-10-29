import SwiftUI

/// A modifier key that is part of a keyboard shortcut.
enum ShortcutModifier: Hashable, Sendable, CaseIterable {
    case command
    case shift
    case option
    case control

    var eventModifiers: EventModifiers {
        switch self {
        case .command: .command
        case .shift: .shift
        case .option: .option
        case .control: .control
        }
    }
}
