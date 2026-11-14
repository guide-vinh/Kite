import Foundation

/// The link at a cell (brief T12 A3): the URI to hand to `HyperlinkOpenPolicy`, where it comes from, and the cells to
/// underline.
public struct TerminalLinkTarget: Sendable, Equatable {
    /// The URI as given (OSC 8) or as printed (detected); never logged.
    public let uri: String
    public let source: TerminalLinkSource
    /// The cells, one half-open range per line in reading order: `lowerBound` is the first cell, `upperBound` the
    /// column just past the last cell on that line (same line).
    public let cellRanges: [Range<TerminalTextPosition>]
    /// The `path:line[:col]` for `.pathLocation` (then `uri` is its printed text, for the tooltip only); `nil`
    /// otherwise.
    public let pathLocation: TerminalPathLocation?

    public init(
        uri: String,
        source: TerminalLinkSource,
        cellRanges: [Range<TerminalTextPosition>],
        pathLocation: TerminalPathLocation? = nil
    ) {
        self.uri = uri
        self.source = source
        self.cellRanges = cellRanges
        self.pathLocation = pathLocation
    }

    /// The target of a detected `path:line[:col]`.
    public init(pathLocation: TerminalPathLocation) {
        self.init(
            uri: pathLocation.text, source: .pathLocation, cellRanges: pathLocation.cellRanges,
            pathLocation: pathLocation
        )
    }
}
