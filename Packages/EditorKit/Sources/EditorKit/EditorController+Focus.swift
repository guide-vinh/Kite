import AppKit

/// Keyboard focus reports and scrolling a requested selection into view.
extension EditorController {
    /// Whether the window's first responder is inside this editor: the text view, or the find bar's field (its field
    /// editor is a descendant of the scroll view). `false` outside a window.
    var hasKeyboardFocus: Bool {
        guard let responder = textView.window?.firstResponder as? NSView else {
            return false
        }
        return responder.isDescendant(of: scrollView)
    }

    /// Reports a change of `hasKeyboardFocus` through `onFocusChange`.
    func reportFocus() {
        let isFocused = hasKeyboardFocus
        guard isFocused != lastReportedFocus else {
            return
        }
        lastReportedFocus = isFocused
        onFocusChange?(isFocused)
    }

    /// Lays the text out down to `range` (non-contiguous layout may not have reached it) and scrolls it into view.
    func reveal(_ range: NSRange) {
        textView.layoutManager?.ensureLayout(forCharacterRange: NSRange(location: 0, length: NSMaxRange(range)))
        textView.scrollRangeToVisible(range)
    }
}
