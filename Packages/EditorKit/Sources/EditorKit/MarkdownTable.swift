/// A GitHub pipe table: a header row, a delimiter row giving each column's alignment, then body rows. Every row has
/// exactly as many cells as the header (short rows are padded with empty cells, extra cells dropped).
public struct MarkdownTable: Sendable, Equatable {
    public let header: [String]
    public let alignments: [MarkdownTableAlignment]
    public let rows: [[String]]

    public init(header: [String], alignments: [MarkdownTableAlignment], rows: [[String]]) {
        self.header = header
        self.alignments = alignments
        self.rows = rows
    }
}
