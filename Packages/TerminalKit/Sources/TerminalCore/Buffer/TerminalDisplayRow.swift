import Foundation

/// A line ready to draw like a screen row (brief T11 A3): a `TerminalRow` whose style and link ids refer to the
/// local tables of this value, not to the emulator's tables. Built by `TerminalScrollbackLine.displayRow(columns:)`
/// and `TerminalBufferReader.displayRow(_:)`.
public struct TerminalDisplayRow: Sendable, Equatable {
    /// The cells, clusters and soft-wrap mark. `TerminalCell.styleID` keys `styles`; `TerminalCell.linkID` keys
    /// `links`.
    public let row: TerminalRow
    /// Local style ids; `TerminalCell.defaultStyleID` (0) is always present and is the default style.
    public let styles: [UInt32: TerminalStyle]
    /// Local link ids; `TerminalCell.noLinkID` (0) means no link and is never a key.
    public let links: [UInt16: TerminalHyperlink]

    public init(row: TerminalRow, styles: [UInt32: TerminalStyle], links: [UInt16: TerminalHyperlink]) {
        self.row = row
        self.styles = styles
        self.links = links
    }

    /// The style of the cell at `column` (0-based, inside the row); the default for an unknown id.
    public func style(at column: Int) -> TerminalStyle {
        styles[row.cells[column].styleID] ?? .default
    }

    /// The link of the cell at `column` (0-based, inside the row); `nil` without one.
    public func hyperlink(at column: Int) -> TerminalHyperlink? {
        links[row.cells[column].linkID]
    }
}
