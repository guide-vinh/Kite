import Foundation

/// A URL found in the text of the terminal (brief T12 A2): the URI exactly as printed and the cells it covers.
public struct TerminalDetectedURL: Sendable, Equatable {
    /// The URI as printed (scheme case kept). Only for underlining and for `HyperlinkOpenPolicy`; never logged.
    public let uri: String
    /// The cells, one half-open range per line in reading order: `lowerBound` is the first cell, `upperBound` the
    /// column just past the last cell on that line (same line). A wide character covers both its columns.
    public let cellRanges: [Range<TerminalTextPosition>]

    public init(uri: String, cellRanges: [Range<TerminalTextPosition>]) {
        self.uri = uri
        self.cellRanges = cellRanges
    }
}
