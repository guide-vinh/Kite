import CoreGraphics
import Foundation

/// What makes the editor strip scroll its active chip into view (audit 0.1.10 D2): the active tab, and the strip's
/// layout, tab count and room, so a strip that starts to overflow (tabs moved in at once, a narrower window) shows
/// its active chip too.
struct EditorTabStripReveal: Equatable {
    let active: UUID?
    let layout: TerminalTabStripLayout
    let count: Int
    let available: CGFloat
}
