import SwiftTerm

/// The SwiftTerm view's selection state for brief SEL1 (`KiteTerminalView+SelectionKeeping`).
struct SwiftTermSelectionKeeping {
    /// The selection as last checked against the output; `nil` until a press ends or a check records it.
    var snapshot: SwiftTermSelectionSnapshot?
    /// A check after output is queued.
    var isCheckQueued = false
    /// The cell of a local single press, where its first drag starts the selection.
    var pressAnchor: Position?
    /// An Option-press turned SwiftTerm's mouse reporting off for this press; turned back on at its release.
    var restoresMouseReporting = false
}
