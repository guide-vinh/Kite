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
    /// The image path for `.imagePath` (then `uri` is its first candidate, for the tooltip only); `nil` otherwise.
    public let imagePath: TerminalImagePath?
    /// The folder path for `.folderPath` (then `uri` is the reading that names the folder); `nil` otherwise.
    public let folderPath: TerminalImagePath?

    public init(
        uri: String,
        source: TerminalLinkSource,
        cellRanges: [Range<TerminalTextPosition>],
        pathLocation: TerminalPathLocation? = nil,
        imagePath: TerminalImagePath? = nil,
        folderPath: TerminalImagePath? = nil
    ) {
        self.uri = uri
        self.source = source
        self.cellRanges = cellRanges
        self.pathLocation = pathLocation
        self.imagePath = imagePath
        self.folderPath = folderPath
    }

    /// The target of a detected image path, underlining `candidate` (one of `imagePath`'s; the first by default).
    public init(imagePath: TerminalImagePath, candidate: TerminalImagePath.Candidate? = nil) {
        let shown = candidate ?? imagePath.candidates.first
        self.init(
            uri: shown?.path ?? "", source: .imagePath, cellRanges: shown?.cellRanges ?? [], imagePath: imagePath
        )
    }

    /// The target of a folder path, underlining `candidate` (the one of `folderPath`'s that names the folder).
    public init(folderPath: TerminalImagePath, candidate: TerminalImagePath.Candidate) {
        self.init(
            uri: candidate.path, source: .folderPath, cellRanges: candidate.cellRanges, folderPath: folderPath
        )
    }

    /// The target of a detected `path:line[:col]`.
    public init(pathLocation: TerminalPathLocation) {
        self.init(
            uri: pathLocation.text, source: .pathLocation, cellRanges: pathLocation.cellRanges,
            pathLocation: pathLocation
        )
    }
}
