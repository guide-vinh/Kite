/// One `@@ -a,b +c,d @@` hunk of a patch.
public struct GitDiffHunk: Sendable, Equatable {
    public var oldStart: Int
    public var oldCount: Int
    public var newStart: Int
    public var newCount: Int
    /// Text after the closing `@@` (without the separating space); may be empty. Display only.
    public var heading: String
    public var lines: [GitDiffLine]

    public init(oldStart: Int, oldCount: Int, newStart: Int, newCount: Int, heading: String, lines: [GitDiffLine]) {
        self.oldStart = oldStart
        self.oldCount = oldCount
        self.newStart = newStart
        self.newCount = newCount
        self.heading = heading
        self.lines = lines
    }
}
