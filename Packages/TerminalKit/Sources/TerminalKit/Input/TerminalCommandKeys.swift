import AppKit
import TerminalCore

/// The key an `NSTextInputClient` command selector stands for when no key event is being handled (a command an input
/// method or the system sends on its own). Any other selector sends nothing and does not beep.
enum TerminalCommandKeys {
    static func keyEvent(for selector: Selector) -> KeyEvent? {
        switch selector {
        case #selector(NSResponder.deleteBackward(_:)): KeyEvent(key: .backspace)
        case #selector(NSResponder.insertNewline(_:)): KeyEvent(key: .enter)
        case #selector(NSResponder.insertTab(_:)): KeyEvent(key: .tab)
        case #selector(NSResponder.insertBacktab(_:)): KeyEvent(key: .tab, modifiers: .shift)
        case #selector(NSResponder.cancelOperation(_:)): KeyEvent(key: .escape)
        case #selector(NSResponder.deleteForward(_:)): KeyEvent(key: .forwardDelete)
        case #selector(NSResponder.moveUp(_:)): KeyEvent(key: .up)
        case #selector(NSResponder.moveDown(_:)): KeyEvent(key: .down)
        case #selector(NSResponder.moveLeft(_:)): KeyEvent(key: .left)
        case #selector(NSResponder.moveRight(_:)): KeyEvent(key: .right)
        default: nil
        }
    }
}
