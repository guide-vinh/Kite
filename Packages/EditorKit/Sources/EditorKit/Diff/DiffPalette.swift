import CoreKit

/// The diff view's own colours (the App maps them from its theme); code colours are the `SyntaxPalette`'s.
public struct DiffPalette: Sendable, Equatable {
    public let addedBackground: TerminalColor
    public let removedBackground: TerminalColor
    public let addedEmphasis: TerminalColor
    public let removedEmphasis: TerminalColor
    public let addedText: TerminalColor
    public let removedText: TerminalColor
    public let gutterAdded: TerminalColor
    public let gutterRemoved: TerminalColor
    public let hunkBackground: TerminalColor
    public let hunkText: TerminalColor
    /// A split view's blank row.
    public let filler: TerminalColor
    /// The line between a split view's columns.
    public let separator: TerminalColor
    /// A conflicted file's marker, ours and theirs rows.
    public let conflict: DiffConflictColors

    public init(
        addedBackground: TerminalColor,
        removedBackground: TerminalColor,
        addedEmphasis: TerminalColor,
        removedEmphasis: TerminalColor,
        addedText: TerminalColor,
        removedText: TerminalColor,
        gutterAdded: TerminalColor,
        gutterRemoved: TerminalColor,
        hunkBackground: TerminalColor,
        hunkText: TerminalColor,
        filler: TerminalColor,
        separator: TerminalColor,
        conflict: DiffConflictColors
    ) {
        self.addedBackground = addedBackground
        self.removedBackground = removedBackground
        self.addedEmphasis = addedEmphasis
        self.removedEmphasis = removedEmphasis
        self.addedText = addedText
        self.removedText = removedText
        self.gutterAdded = gutterAdded
        self.gutterRemoved = gutterRemoved
        self.hunkBackground = hunkBackground
        self.hunkText = hunkText
        self.filler = filler
        self.separator = separator
        self.conflict = conflict
    }
}
