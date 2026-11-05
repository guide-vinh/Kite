import Foundation

/// The hyperlink part of `TerminalScreenSnapshot` (brief T7 round B; format in its doc comment). Nothing is written
/// when no cell has a link, so every earlier golden stays byte-identical.
extension TerminalScreenSnapshot {
    static func linkLines(of screen: TerminalScreen, includeScrollback: Bool) -> [String] {
        var lines: [String] = []
        if includeScrollback {
            for index in 0 ..< screen.scrollbackCount {
                let line = screen.scrollbackLine(at: index)
                let runs = linkRuns(columns: line.columns, link: line.hyperlink(at:)) { linkText($0) }
                if let runs {
                    lines.append("links ~\(index + 1): " + runs)
                }
            }
        }
        var usedIDs = Set<UInt16>()
        for index in 0 ..< screen.rows {
            let cells = screen.row(at: index).cells
            let runs = linkRuns(columns: cells.count, link: { column -> UInt16? in
                let id = cells[column].linkID
                return id == TerminalCell.noLinkID ? nil : id
            }, text: { String($0) })
            if let runs {
                lines.append("links r\(index + 1): " + runs)
                usedIDs.formUnion(cells.map(\.linkID).filter { $0 != TerminalCell.noLinkID })
            }
        }
        if !usedIDs.isEmpty {
            lines.append("hyperlinks:")
            for id in usedIDs.sorted() {
                lines.append("  \(id) " + (screen.hyperlink(for: id).map(linkText) ?? "?"))
            }
        }
        return lines
    }

    /// Runs of equal non-`nil` links as `c<a>-<b> -> <text>` (1-based inclusive columns) joined by `; `; `nil` when
    /// no column has a link.
    private static func linkRuns<Link: Equatable>(
        columns: Int,
        link: (Int) -> Link?,
        text: (Link) -> String
    ) -> String? {
        var runs: [String] = []
        var column = 0
        while column < columns {
            let runLink = link(column)
            var end = column + 1
            while end < columns, link(end) == runLink {
                end += 1
            }
            if let runLink {
                runs.append("c\(column + 1)-\(end) -> " + text(runLink))
            }
            column = end
        }
        return runs.isEmpty ? nil : runs.joined(separator: "; ")
    }

    /// `<uri>`, then ` id=<id>` when the link has one.
    private static func linkText(_ link: TerminalHyperlink) -> String {
        link.uri + (link.id.map { " id=" + $0 } ?? "")
    }
}
