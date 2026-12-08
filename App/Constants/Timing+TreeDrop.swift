import Foundation

/// Files dragged over the file tree (FR-TREE-24).
extension Timing {
    /// How long a drag rests on a collapsed folder before it opens: long enough to pass over it, about Finder's delay.
    static let treeSpringOpenDelay: Duration = .milliseconds(700)
    /// How long dropped files wait for the end of their drag when AppKit does not report it.
    static let treeDropSettle: Duration = .milliseconds(500)
}
