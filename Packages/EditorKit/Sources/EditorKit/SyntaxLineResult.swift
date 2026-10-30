/// The tokens of one line and the state it leaves open for the next line.
public struct SyntaxLineResult: Sendable, Equatable {
    /// Sorted by position, non-overlapping.
    public let tokens: [SyntaxToken]
    public let endState: LineState

    public init(tokens: [SyntaxToken], endState: LineState) {
        self.tokens = tokens
        self.endState = endState
    }
}
