import Foundation

/// The hyperlinks of a scrollback line (brief T7 round B): runs of resolved `TerminalHyperlink` values, stored only
/// when a kept cell has a link, and counted in the line's byte estimate.
extension TerminalScrollbackLine {
    /// The link of the cell at `column`; `nil` without one or past `columns`.
    public func hyperlink(at column: Int) -> TerminalHyperlink? {
        guard column >= 0, column < columns else {
            return nil
        }
        var low = 0
        var high = linkRuns.count
        while low < high {
            let middle = (low + high) / 2
            if Int(linkRuns[middle].start) <= column {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? linkRuns[low - 1].link : nil
    }

    /// One run per change of link id, starting at the first linked cell; empty when no cell has a link. A linked
    /// cell whose id the table no longer holds counts as unlinked.
    static func linkRuns(
        of cells: UnsafeBufferPointer<TerminalCell>,
        links: TerminalHyperlinkTable
    ) -> ContiguousArray<TerminalLinkRun> {
        var runs = ContiguousArray<TerminalLinkRun>()
        var previousID = TerminalCell.noLinkID
        var column = 0
        while column < cells.count {
            let id = cells[column].linkID
            if id != previousID {
                previousID = id
                runs.append(TerminalLinkRun(start: UInt16(column), link: links.link(for: id)))
            }
            column += 1
        }
        return runs
    }

    /// Bytes the link runs hold: the array, plus the UTF-8 bytes of each run's URI and id (counted per run even
    /// when strings share storage, so the estimate errs high).
    var linkBytes: Int {
        guard !linkRuns.isEmpty else {
            return 0
        }
        var bytes = Self.arrayBufferOverheadBytes + linkRuns.count * MemoryLayout<TerminalLinkRun>.stride
        for run in linkRuns {
            if let link = run.link {
                bytes += link.uri.utf8.count + (link.id?.utf8.count ?? 0)
            }
        }
        return bytes
    }
}
