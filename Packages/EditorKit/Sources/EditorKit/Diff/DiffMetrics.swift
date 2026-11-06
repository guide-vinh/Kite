/// The diff view's sizes in points, already scaled by the App (its `Layout` holds the spec's values).
public struct DiffMetrics: Sendable, Equatable {
    public let rowHeight: Double
    public let hunkRowHeight: Double
    /// The coloured bar at the row's leading edge.
    public let barWidth: Double
    /// One line-number column.
    public let numberColumnWidth: Double
    /// Gap between a line number and the end of its column.
    public let numberTrailingInset: Double
    public let signColumnWidth: Double
    /// Corner radius of a word emphasis plate.
    public let emphasisRadius: Double
    /// Empty space after the longest line.
    public let trailingInset: Double
    /// Size of line numbers.
    public let numberFontSize: Double
    /// Size of hunk headers.
    public let hunkFontSize: Double

    public init(
        rowHeight: Double,
        hunkRowHeight: Double,
        barWidth: Double,
        numberColumnWidth: Double,
        numberTrailingInset: Double,
        signColumnWidth: Double,
        emphasisRadius: Double,
        trailingInset: Double,
        numberFontSize: Double,
        hunkFontSize: Double
    ) {
        self.rowHeight = rowHeight
        self.hunkRowHeight = hunkRowHeight
        self.barWidth = barWidth
        self.numberColumnWidth = numberColumnWidth
        self.numberTrailingInset = numberTrailingInset
        self.signColumnWidth = signColumnWidth
        self.emphasisRadius = emphasisRadius
        self.trailingInset = trailingInset
        self.numberFontSize = numberFontSize
        self.hunkFontSize = hunkFontSize
    }
}
