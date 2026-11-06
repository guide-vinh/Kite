@testable import TerminalCore

/// The fuzz memory invariant (spec "Test strategy" D "total engine memory below a bound", TE-SEC-06, brief T18 A):
/// the engine's own accounting of what it holds, part by part, against a bound made only of the screen's caps and
/// `TerminalLimits`. Not process memory: these are the parts a hostile program can make grow.
///
/// Parts: both grids (cells and cluster scalars), the scrollback (its own byte estimate), the style table, the
/// hyperlink table (URI and id bytes), the pending replies, the title and title stack, the OSC 7 directory.
enum EngineMemoryBound {
    struct Part: Equatable {
        let name: String
        let used: Int
        let bound: Int
    }

    private static let cellBytes = MemoryLayout<TerminalCell>.stride
    private static let scalarBytes = MemoryLayout<Unicode.Scalar>.stride
    private static let styleBytes = MemoryLayout<TerminalStyle>.stride
    /// The shown and the not-shown screen.
    private static let gridCount = 2

    /// The first part over its bound, or the total over the sum of the bounds; `nil` when everything fits.
    static func violation(in screen: TerminalScreen) -> String? {
        let parts = parts(of: screen)
        let links = screen.hyperlinks.ids.compactMap { screen.hyperlinks.link(for: $0) }
        if links.contains(where: {
            $0.uri.utf8.count > TerminalLimits.maxHyperlinkURIBytes
                || ($0.id?.utf8.count ?? 0) > TerminalLimits.maxHyperlinkIDBytes
        }) {
            return "engine memory: a stored link is over the URI or id cap"
        }
        if let part = parts.first(where: { $0.used > $0.bound }) {
            return "engine memory: \(part.name) holds \(part.used) bytes, bound \(part.bound)"
        }
        let used = parts.reduce(0) { $0 + $1.used }
        let bound = parts.reduce(0) { $0 + $1.bound }
        return used > bound ? "engine memory: \(used) bytes in total, bound \(bound)" : nil
    }

    static func parts(of screen: TerminalScreen) -> [Part] {
        let host = screen.host
        let titles = ([host.title] + host.titleStack).reduce(0) { $0 + $1.utf8.count }
        return [
            Part(name: "grids", used: gridBytes(screen.grid) + gridBytes(screen.inactiveGrid), bound: gridBound),
            Part(name: "scrollback", used: screen.scrollback.byteCount, bound: screen.scrollback.byteCap),
            Part(name: "styles", used: screen.styles.count * styleBytes, bound: screen.styles.maxCount * styleBytes),
            Part(name: "hyperlinks", used: linkBytes(screen), bound: screen.hyperlinks.maxCount * linkBound),
            Part(name: "replies", used: host.replies.bytes.count, bound: host.replies.capacity),
            Part(name: "titles", used: titles, bound: (TerminalLimits.maxTitleStackDepth + 1) * titleBound),
            Part(
                name: "working directory",
                used: host.workingDirectory?.utf8.count ?? 0,
                bound: TerminalLimits.maxWorkingDirectoryBytes
            ),
        ]
    }

    /// Both grids at the largest size, every cell holding a full cluster.
    private static var gridBound: Int {
        gridCount * TerminalLimits.maxColumns * TerminalLimits.maxRows
            * (cellBytes + TerminalLimits.maxScalarsPerCell * scalarBytes)
    }

    private static var linkBound: Int {
        TerminalLimits.maxHyperlinkURIBytes + TerminalLimits.maxHyperlinkIDBytes
    }

    /// A title comes from one OSC payload, so its UTF-8 is never longer than the payload cap.
    private static var titleBound: Int {
        TerminalLimits.maxOSCPayloadBytes
    }

    private static func gridBytes(_ grid: ContiguousArray<TerminalRow>) -> Int {
        grid.reduce(0) { total, row in
            total + row.cells.count * cellBytes + row.clusters.reduce(0) { $0 + $1.count * scalarBytes }
        }
    }

    private static func linkBytes(_ screen: TerminalScreen) -> Int {
        screen.hyperlinks.ids.reduce(0) { total, id in
            guard let link = screen.hyperlinks.link(for: id) else {
                return total
            }
            return total + link.uri.utf8.count + (link.id?.utf8.count ?? 0)
        }
    }
}
