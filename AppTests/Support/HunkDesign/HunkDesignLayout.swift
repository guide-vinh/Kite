import CoreGraphics
@testable import Kite

/// Sizes of the HUNKS prototypes; on approval they move to `Layout+Diff.swift`.
enum HunkDesignLayout {
    /// A header chip: shorter than the 24 pt hunk row, so it sits inside it with 3 pt above and below.
    static let chipHeight: ScalableLength = 18
    /// Between two chips.
    static let gap: ScalableLength = 6
    /// The chips' and icons' distance from the column's trailing edge.
    static let trailingInset: ScalableLength = 8
    /// Between the `@@` text and the first link (option C), and between two links.
    static let linkLead: ScalableLength = 14
    static let linkGap: ScalableLength = 6
    static let linkSeparator = "·"
    /// The discard card's preview strip: rows shown at most.
    static let previewRows = 6
    static let previewRowHeight: ScalableLength = 18
}
