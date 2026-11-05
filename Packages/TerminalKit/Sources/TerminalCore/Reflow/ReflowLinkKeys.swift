import Foundation

/// Link identities during one reflow (brief T13 item 4). A grid cell keeps its link id as its key (> 0), so a link
/// that stays on the screen keeps its id. Each link run of a scrollback line gets a key of its own (< 0): adjacent
/// runs stay apart when the line is stored again, and each run gets one id when it is pulled back to the grid.
struct ReflowLinkKeys: Sendable {
    /// The key of a cell without a link.
    static let none = 0

    /// The link of key `-(i + 1)` at index `i`.
    private var runLinks: [TerminalHyperlink] = []

    /// The key of a grid cell with link id `id` (`TerminalCell.noLinkID` gives `none`).
    static func key(forLinkID id: UInt16) -> Int {
        Int(id)
    }

    /// A new key for a scrollback link run holding `link`; `none` for a run without a link.
    mutating func key(forRun link: TerminalHyperlink?) -> Int {
        guard let link else {
            return Self.none
        }
        runLinks.append(link)
        return -runLinks.count
    }

    /// The link behind `key`: a grid id resolved through `table`, or a scrollback run's link.
    func link(for key: Int, table: TerminalHyperlinkTable) -> TerminalHyperlink? {
        key > Self.none ? table.link(for: UInt16(truncatingIfNeeded: key)) : runLink(for: key)
    }

    /// The link of the scrollback run `key` (< 0); `nil` for any other key.
    func runLink(for key: Int) -> TerminalHyperlink? {
        let index = -key - 1
        return index >= 0 && index < runLinks.count ? runLinks[index] : nil
    }
}
