import AppKit

/// Measures where the editor's text starts in a hosted window: the distance in pt from the window's top edge to the
/// top of the editor's scroll view (the text area) and to the first line fragment's top (the first code line).
@MainActor
enum EditorTopProbe {
    /// The editor's text view in `window` (the one whose scroll view has the line-number ruler).
    static func textView(in window: NSWindow) -> NSTextView? {
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let textView = view as? NSTextView, textView.enclosingScrollView?.hasVerticalRuler == true {
                return textView
            }
            pending += view.subviews
        }
        return nil
    }

    /// Window top to the top of the editor's scroll view (the text area, gutter included).
    static func textAreaTop(in window: NSWindow) -> CGFloat? {
        guard let scrollView = textView(in: window)?.enclosingScrollView else {
            return nil
        }
        return window.frame.height - scrollView.convert(scrollView.bounds, to: nil).maxY
    }

    /// Window top to the first line fragment's top (TextKit 1, as the editor uses; the container inset included).
    static func firstLineTop(in window: NSWindow) -> CGFloat? {
        guard let textView = textView(in: window), let layoutManager = textView.layoutManager,
              layoutManager.numberOfGlyphs > 0
        else {
            return nil
        }
        let fragment = layoutManager.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil)
        let top = NSPoint(x: fragment.minX, y: fragment.minY + textView.textContainerOrigin.y)
        return window.frame.height - textView.convert(top, to: nil).y
    }
}
