import Foundation

/// OSC 8 hyperlinks (TE-SEQ-31, Egmont Koblinger's spec): `OSC 8 ; params ; URI ST`.
///
/// Every OSC 8 first ends the open link. Then:
/// - an empty URI only ends it (handled);
/// - `params` are `key=value` pairs split by `:`; only `id` is used and must be at most
///   `TerminalLimits.maxHyperlinkIDBytes` of printable ASCII (an empty `id=` counts as none);
/// - the URI must be at most `TerminalLimits.maxHyperlinkURIBytes` of bytes 0x21–0x7E.
///
/// A sequence breaking a rule (or without the second `;`) is ignored (counted) and leaves no link open. Otherwise
/// the link opens: every cell printed until the next OSC 8 (or RIS) gets its `linkID`; cells blanked by erase,
/// insert, delete or scroll get none. Links with the same `id` and URI share one id; a link without `id` gets a new
/// id each time. When the table is full it is compacted to the ids cells of either screen use (amortised like the
/// style table: the first time at once, later only after `styleCompactionScreensPerRun × columns × rows` cell
/// writes); if it is still full the link is not stored, the cells get no link and `droppedHyperlinkCount` grows.
extension TerminalScreen {
    private static let paramsSeparator = UInt8(ascii: ";")
    private static let pairSeparator = UInt8(ascii: ":")
    private static let idKey = Array("id=".utf8)
    private static let uriBytes = UInt8(0x21) ... UInt8(0x7E)

    /// The link of `linkID` (from `TerminalCell.linkID`); `nil` for `TerminalCell.noLinkID` or an unknown id.
    public func hyperlink(for linkID: UInt16) -> TerminalHyperlink? {
        hyperlinks.link(for: linkID)
    }

    mutating func applyHyperlink(_ argument: ArraySlice<UInt8>) -> SequenceOutcome {
        currentLinkID = TerminalCell.noLinkID
        guard let separator = argument.firstIndex(of: Self.paramsSeparator) else {
            return .ignored
        }
        let uri = argument[(separator + 1)...]
        if uri.isEmpty {
            return .handled
        }
        guard uri.count <= TerminalLimits.maxHyperlinkURIBytes, uri.allSatisfy(Self.uriBytes.contains),
              let id = Self.linkIDParameter(argument[..<separator])
        else {
            return .ignored
        }
        let link = TerminalHyperlink(uri: String(decoding: uri, as: UTF8.self), id: id.isEmpty ? nil : id)
        currentLinkID = storeHyperlink(link)
        return .handled
    }

    /// The `id` value of `params` (empty when there is none); `nil` when it breaks the length or byte rule.
    private static func linkIDParameter(_ params: ArraySlice<UInt8>) -> String? {
        var id: ArraySlice<UInt8> = []
        for pair in params.split(separator: pairSeparator) where pair.starts(with: idKey) {
            id = pair.dropFirst(idKey.count)
        }
        guard id.count <= TerminalLimits.maxHyperlinkIDBytes, id.allSatisfy(uriBytes.contains) else {
            return nil
        }
        return String(decoding: id, as: UTF8.self)
    }

    /// The id of `link`: a shared one, a new one, or `noLinkID` (counted) when the table stays full.
    mutating func storeHyperlink(_ link: TerminalHyperlink) -> UInt16 {
        if let shared = hyperlinks.sharedID(for: link) {
            return shared
        }
        if hyperlinks.isFull, isLinkCompactionDue {
            compactHyperlinks()
        }
        guard let id = hyperlinks.add(link) else {
            droppedHyperlinkCount += 1
            return TerminalCell.noLinkID
        }
        return id
    }

    private var isLinkCompactionDue: Bool {
        hyperlinks.compactionCount == 0 ||
            hyperlinks.cellWritesSinceCompaction >= Self.styleCompactionScreensPerRun * columns * rows
    }

    /// Frees the link ids no cell of either grid uses, keeping the open link (reflow can compact while one is open,
    /// brief T13).
    mutating func compactHyperlinks() {
        var used = [Bool](repeating: false, count: hyperlinks.maxCount + 1)
        if Int(currentLinkID) < used.count {
            used[Int(currentLinkID)] = true
        }
        for grid in [grid, inactiveGrid] {
            for row in grid {
                for cell in row.cells where Int(cell.linkID) < used.count {
                    used[Int(cell.linkID)] = true
                }
            }
        }
        hyperlinks.compact(keeping: used)
    }
}
