/// One highlighted range of a line.
public struct SyntaxToken: Sendable, Equatable, Hashable {
    /// UTF-16 offsets within the line (compatible with `NSString`/`NSRange`), never empty, never past the line end.
    public let range: Range<Int>
    public let role: SyntaxTokenRole

    public init(range: Range<Int>, role: SyntaxTokenRole) {
        self.range = range
        self.role = role
    }
}
