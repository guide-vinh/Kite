import Foundation

/// TREEFILES A3.script verbs.
extension Timing {
    /// How long a tree step waits for a row before it says the row never came.
    public static let treeWait: Duration = .seconds(10)
    /// The poll interval while timing how long a new file takes to show.
    public static let treePoll: Duration = .milliseconds(20)
}
