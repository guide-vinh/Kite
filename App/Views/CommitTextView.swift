import AppKit

/// The commit message's text view: it reports the keyboard's coming and going, and its width changing.
final class CommitTextView: NSTextView {
    var onFocusChange: ((Bool) -> Void)?
    var onWidthChange: (() -> Void)?
    /// A focus request that came before the view joined a window.
    var wantsFocus = false

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted {
            onFocusChange?(true)
        }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted {
            onFocusChange?(false)
        }
        return accepted
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            onFocusChange?(false) // Left with the tab: no `resignFirstResponder` is promised.
        }
        if wantsFocus, let window {
            wantsFocus = false
            window.makeFirstResponder(self)
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        let widthChanged = newSize.width != frame.width
        super.setFrameSize(newSize)
        if widthChanged {
            onWidthChange?()
        }
    }
}
