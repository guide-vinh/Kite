import CoreGraphics
import TerminalCore

/// The ⌘-hover state of the own terminal view (brief T12 B1). Main-thread only (held by `TerminalGridView`).
struct TerminalLinkHoverState {
    /// The pointer in view coordinates as of the last `mouseMoved`; nil once it left the view.
    var pointer: CGPoint?
    /// ⌘ is held, as of the last mouse or modifier event.
    var isCommandHeld = false
    /// The link under the pointer while ⌘ is held: its cells are underlined, the cursor is the pointing hand and the
    /// tooltip shows its target. Nil otherwise.
    var target: TerminalLinkTarget?
}
