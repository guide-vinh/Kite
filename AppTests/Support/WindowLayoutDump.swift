import AppKit

/// A window's geometry as text, one fact per line, for comparing two renders with `diff`: the window, its content view,
/// each split view with its subviews, then every view of the tree (type and frame in window coordinates).
@MainActor
enum WindowLayoutDump {
    static func lines(of window: NSWindow) -> [String] {
        guard let content = window.contentView else {
            return []
        }
        let views = allViews(in: content)
        let splits = views.compactMap { $0 as? NSSplitView }
        return [
            "window frame \(window.frame)",
            "window contentLayoutRect \(window.contentLayoutRect)",
            "content frame \(content.frame)",
        ]
            + splits.enumerated().flatMap { index, split in splitLines(split, index: index) }
            + views.map { "view \(type(of: $0)) \(frame(of: $0)) hidden=\($0.isHiddenOrHasHiddenAncestor)" }
    }

    private static func splitLines(_ split: NSSplitView, index: Int) -> [String] {
        ["split \(index) \(type(of: split)) \(frame(of: split))"]
            + split.subviews.enumerated().map { "split \(index).\($0) \(frame(of: $1))" }
    }

    private static func frame(of view: NSView) -> NSRect {
        view.convert(view.bounds, to: nil)
    }

    private static func allViews(in view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(allViews(in:))
    }
}
