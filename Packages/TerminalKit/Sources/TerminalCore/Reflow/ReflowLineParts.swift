import Foundation

/// The arrays of a scrollback line built column by column from reflowed cells (brief T13), with the same run rules
/// as `TerminalScrollbackLine.init(row:styles:links:)`: a style run at column 0 and at each change of style, a link
/// run at each change of link key (the first at the first linked cell).
struct ReflowLineParts {
    private(set) var scalars = ContiguousArray<Unicode.Scalar>()
    private(set) var starts = ContiguousArray<UInt16>()
    private(set) var widths = ContiguousArray<TerminalCellWidth>()
    private(set) var styleRuns = ContiguousArray<TerminalStyleRun>()
    private(set) var linkRuns = ContiguousArray<TerminalLinkRun>()
    /// True when a run has a style other than the default (otherwise the line stores no style runs).
    private(set) var hasStyle = false
    private var previousLinkKey = ReflowLinkKeys.none
    /// The style of the last run (runs store it packed; comparing this avoids unpacking it per cell).
    private var lastRunStyle = TerminalStyle.default

    /// Appends `cell` (both columns of a wide one), whose link resolves to `link`.
    mutating func append(_ cell: ReflowCell, link: TerminalHyperlink?) {
        let column = widths.count
        if lastRunStyle != cell.style || column == 0 {
            hasStyle = hasStyle || cell.style != .default
            lastRunStyle = cell.style
            styleRuns.append(TerminalStyleRun(start: UInt16(truncatingIfNeeded: column), style: cell.style))
        }
        if cell.linkKey != previousLinkKey {
            previousLinkKey = cell.linkKey
            linkRuns.append(TerminalLinkRun(start: UInt16(truncatingIfNeeded: column), link: link))
        }
        starts.append(UInt16(truncatingIfNeeded: scalars.count))
        if let cluster = cell.cluster {
            scalars.append(contentsOf: cluster)
        } else {
            scalars.append(cell.scalar)
        }
        if cell.isWide {
            widths.append(.wideHead)
            starts.append(UInt16(truncatingIfNeeded: scalars.count))
            widths.append(.wideTail)
        } else {
            widths.append(.narrow)
        }
    }
}
