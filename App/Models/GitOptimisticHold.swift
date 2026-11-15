import CoreKit

/// What the Changes panel remembers while one optimistic move holds (UX1-09), from the moment its row moved until git
/// returns (review C-m2, C-m3).
struct GitOptimisticHold: Sendable, Equatable {
    /// The moved file. Its row is on the new side before git has run, so a click on it opens its diff only after.
    let path: GitRepositoryPath
    /// The selection right after the row moved. A failure gives back the selection from before the move only while
    /// this is still the selection: a row the user clicked meanwhile stays selected.
    let selectionShown: Set<GitChangeRowID>
    /// The moved file's row the user clicked during the hold: its diff opens when git ends, if it is still selected.
    var deferredOpen: GitChangeRowID?
    /// Whether that click pins the diff tab (a double click or ↩).
    var deferredPinned = false
}
