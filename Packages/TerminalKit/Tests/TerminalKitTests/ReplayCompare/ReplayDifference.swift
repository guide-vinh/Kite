/// One difference between TerminalCore and SwiftTerm in a replay comparison (brief T16 B2). `ours` and `swiftTerm`
/// may hold screen text, so a difference is only ever written to the report file in the ignored recordings folder.
struct ReplayDifference: Equatable, Sendable {
    enum Category: String, Sendable, CaseIterable {
        /// Normal or alternate screen.
        case screen
        case text
        case attributes
        case cursor
        case modes
        case replies
    }

    var category: Category
    /// The checkpoint index (0-based; the last one is the end of the recording). Replies use the last checkpoint.
    var checkpoint: Int
    /// Where: `row 3`, `row 3 column 5`, `position`, `visibility`, `mode 2004`, `our reply 2`, `SwiftTerm reply 3`.
    var location: String
    var ours: String
    var swiftTerm: String
}
