import Foundation

/// Where the screen sits in the buffer, as `TerminalSelectionSnapshot` needs it (brief KE-A): its line numbers, size
/// and kind. A view builds it from a frame's numbers; `init(reader:)` reads it from a buffer.
public struct TerminalSelectionScreen: Sendable, Equatable {
    /// The absolute number of the screen's first row.
    public var screenFirstLine: Int
    /// The absolute number of the oldest line still in the buffer.
    public var firstLineNumber: Int
    public var rows: Int
    public var columns: Int
    public var isAlternateScreen: Bool

    public init(screenFirstLine: Int, firstLineNumber: Int, rows: Int, columns: Int, isAlternateScreen: Bool) {
        self.screenFirstLine = screenFirstLine
        self.firstLineNumber = firstLineNumber
        self.rows = rows
        self.columns = columns
        self.isAlternateScreen = isAlternateScreen
    }

    public init(reader: TerminalBufferReader) {
        self.init(
            screenFirstLine: reader.screenFirstLine,
            firstLineNumber: reader.firstLineNumber,
            rows: reader.lineRange.upperBound - reader.screenFirstLine,
            columns: reader.columns,
            isAlternateScreen: reader.isAlternateScreen
        )
    }

    /// Same size and same screen (main or alternate): a selection's line numbers still mean the same text.
    func hasSameShape(as other: TerminalSelectionScreen) -> Bool {
        rows == other.rows && columns == other.columns && isAlternateScreen == other.isAlternateScreen
    }
}
