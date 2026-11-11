/// Which save clean-ups are on (`SaveCleanup`; the App's settings `editor.trimsTrailingWhitespaceOnSave` and
/// `editor.ensuresFinalNewlineOnSave`).
public struct SaveCleanupOptions: Sendable, Equatable {
    public var trimsTrailingWhitespace: Bool
    public var ensuresFinalNewline: Bool

    public init(trimsTrailingWhitespace: Bool, ensuresFinalNewline: Bool) {
        self.trimsTrailingWhitespace = trimsTrailingWhitespace
        self.ensuresFinalNewline = ensuresFinalNewline
    }

    /// Whether every clean-up is off.
    public var isEmpty: Bool {
        !trimsTrailingWhitespace && !ensuresFinalNewline
    }
}
