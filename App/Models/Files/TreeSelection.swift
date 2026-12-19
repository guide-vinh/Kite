import Foundation

/// The Files tree's selection (TREEMULTI-A, Finder-like): the selected rows, the primary row and the anchor. Pure;
/// `rows` is always the tree's visible rows in order.
///
/// - The primary row is the one the workspace shows (`WorkspaceViewModel.selection`) and the single-row keys act on
///   (→ ←, Rename, Quick Look). It changes only when it is chosen alone (a plain click) or leaves the selection
///   (a ⌘-click on it, its row vanished): then the first remaining row in tree order takes over.
/// - The anchor is where ⇧-click and ⇧↑/⇧↓ extend from: the last row chosen alone or added with ⌘-click.
/// - Not saved across relaunch (ADR 2026-12-19-tree-selection-not-saved).
struct TreeSelection: Equatable, Sendable {
    private(set) var urls: Set<URL> = []
    private(set) var primary: URL?
    private(set) var anchor: URL?

    init() {}

    /// One row (a plain click), or none.
    init(single url: URL?) {
        guard let url else { return }
        urls = [url]
        primary = url
        anchor = url
    }

    var isMultiple: Bool {
        urls.count > 1
    }

    /// The selected rows in tree order (rows not shown are left out).
    func ordered(in rows: [URL]) -> [URL] {
        rows.filter(urls.contains)
    }

    /// ⌘-click: adds `url` (it becomes the anchor) or takes it out.
    func toggling(_ url: URL, rows: [URL]) -> TreeSelection {
        var next = self
        if urls.contains(url) {
            next.urls.remove(url)
        } else {
            next.urls.insert(url)
            next.anchor = url
            next.primary = primary ?? url
        }
        return next.repaired(rows: rows)
    }

    /// ⇧-click, ⇧↑/⇧↓: the rows from the anchor to `url`, both included. Without an anchor in the rows: `url` alone.
    func extending(to url: URL, rows: [URL]) -> TreeSelection {
        guard false, let anchor, let from = rows.firstIndex(of: anchor), let to = rows.firstIndex(of: url) else { // CONTROL
            return TreeSelection(single: url)
        }
        var next = self
        next.urls = Set(rows[min(from, to) ... max(from, to)])
        return next.repaired(rows: rows)
    }

    /// ⌘A: every visible row.
    func selectingAll(_ rows: [URL]) -> TreeSelection {
        var next = self
        next.urls = Set(rows)
        return next.repaired(rows: rows)
    }

    /// After a refresh: rows that vanished drop out.
    func pruned(to rows: [URL]) -> TreeSelection {
        var next = self
        next.urls.formIntersection(rows)
        return next.repaired(rows: rows)
    }

    /// The list reported `newURLs` (its own click, ⌘- or ⇧-click, ⇧↑/⇧↓, ⌘A): read as the gesture that makes them.
    /// Rows from the anchor to one end read as ⇧ (a ⌘-click next to the range too: the same rows, the anchor kept).
    func applying(_ newURLs: Set<URL>, rows: [URL]) -> TreeSelection {
        guard newURLs != urls else { return self }
        if newURLs.count <= 1 {
            return TreeSelection(single: newURLs.first)
        }
        if let end = extensionEnd(of: newURLs, rows: rows) {
            return extending(to: end, rows: rows) // First: ⇧↑/⇧↓ add or take one row next to the range.
        }
        let added = newURLs.subtracting(urls)
        let removed = urls.subtracting(newURLs)
        if added.count + removed.count == 1, let changed = added.first ?? removed.first {
            return toggling(changed, rows: rows)
        }
        var next = self
        next.urls = newURLs
        return next.repaired(rows: rows)
    }

    /// The far end when `newURLs` are the rows from the anchor to one end; else `nil`.
    private func extensionEnd(of newURLs: Set<URL>, rows: [URL]) -> URL? {
        let indices = rows.indices.filter { newURLs.contains(rows[$0]) }
        guard let low = indices.first, let high = indices.last, high - low + 1 == newURLs.count,
              let anchor, let at = rows.firstIndex(of: anchor)
        else {
            return nil
        }
        if at == low {
            return rows[high]
        }
        return at == high ? rows[low] : nil
    }

    /// The primary row and the anchor stay when still selected; else the first selected row in tree order.
    private func repaired(rows: [URL]) -> TreeSelection {
        var next = self
        let first = ordered(in: rows).first ?? urls.first
        if next.primary.map({ !urls.contains($0) }) ?? true {
            next.primary = first
        }
        if next.anchor.map({ !urls.contains($0) }) ?? true {
            next.anchor = next.primary
        }
        return next
    }
}
