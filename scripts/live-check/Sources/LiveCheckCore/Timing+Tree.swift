import Foundation

/// TREEFILES A3.script verbs.
public extension Timing {
    /// How long a tree step waits for a row before it says the row never came.
    static let treeWait: Duration = .seconds(10)
    /// The poll interval while timing how long a new file takes to show.
    static let treePoll: Duration = .milliseconds(20)
    /// After the tree's scroll bar moved, and how long the rows that came into view may take to have their names.
    static let treeScrollPause: Duration = .milliseconds(100)
    static let treeScrollWait: Duration = .seconds(1)
    /// How long the drag source's panel may take to show, and to hear that its drag ended.
    static let dragSourceStart: Duration = .seconds(5)
    /// How long `kite-drag-source` lives on after its drag (`DragSourceProcess.finish`).
    static let dragHelperLinger: Duration = .seconds(2)
}
