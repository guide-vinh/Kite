import Foundation
import UX1CheckCore

extension Live {
    /// The single ⌘W item, pressed only while `owner` has the keyboard and the item reads "Close Tab", so it never
    /// closes the window by accident.
    func closeFocusedTab(expecting owner: FocusOwner) throws {
        guard focus() == owner else {
            throw Blocked(description: "not closing: the keyboard is with \(focus().rawValue), not \(owner.rawValue)")
        }
        guard let item = menus.item(UILabels.Menu.closeTab), item.title == UILabels.closeTab,
              let chord = item.chord
        else {
            throw Blocked(description: "the File menu has no \"\(UILabels.closeTab)\" item with a key right now")
        }
        try key(chord)
        pause(Timing.settle)
    }

    /// Stops a foreground loop in the focused terminal and clears its line.
    func interruptTerminal() throws {
        guard focus() == .terminal else { return }
        try key(.controlC)
        pause(Timing.shortSettle)
        try key(.controlU)
    }
}
