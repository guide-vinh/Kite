import CoreKit

/// The editor's colors: text area chrome plus one color per `SyntaxTokenRole`.
///
/// Colors are CoreKit `TerminalColor` values (UI-free sRGB) so the App can map its theme into a palette; EditorKit
/// converts them to `NSColor` internally. There is no built-in palette: the App always supplies one.
public struct SyntaxPalette: Sendable, Equatable {
    public let background: TerminalColor
    public let foreground: TerminalColor
    /// Selection fill; may be translucent.
    public let selection: TerminalColor
    /// The band behind the line holding the insertion point; usually translucent.
    public let currentLine: TerminalColor
    public let lineNumber: TerminalColor
    public let lineNumberCurrent: TerminalColor
    public let gutterBackground: TerminalColor
    public let insertionPoint: TerminalColor
    public let keyword: TerminalColor
    public let string: TerminalColor
    public let comment: TerminalColor
    public let number: TerminalColor
    public let type: TerminalColor
    public let function: TerminalColor
    public let punctuation: TerminalColor

    public init(
        background: TerminalColor,
        foreground: TerminalColor,
        selection: TerminalColor,
        currentLine: TerminalColor,
        lineNumber: TerminalColor,
        lineNumberCurrent: TerminalColor,
        gutterBackground: TerminalColor,
        insertionPoint: TerminalColor,
        keyword: TerminalColor,
        string: TerminalColor,
        comment: TerminalColor,
        number: TerminalColor,
        type: TerminalColor,
        function: TerminalColor,
        punctuation: TerminalColor
    ) {
        self.background = background
        self.foreground = foreground
        self.selection = selection
        self.currentLine = currentLine
        self.lineNumber = lineNumber
        self.lineNumberCurrent = lineNumberCurrent
        self.gutterBackground = gutterBackground
        self.insertionPoint = insertionPoint
        self.keyword = keyword
        self.string = string
        self.comment = comment
        self.number = number
        self.type = type
        self.function = function
        self.punctuation = punctuation
    }

    /// The color for text of `role`.
    public func color(for role: SyntaxTokenRole) -> TerminalColor {
        switch role {
        case .keyword: keyword
        case .string: string
        case .comment: comment
        case .number: number
        case .type: type
        case .function: function
        case .punctuation: punctuation
        }
    }
}
