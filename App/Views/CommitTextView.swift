import AppKit

/// The commit message's text view: it reports the keyboard's coming and going, and its width changing. It remembers
/// the responder it took the keyboard from, so a commit that succeeds can give it back (`restorePreviousFocus()`,
/// UX1-17).
final class CommitTextView: NSTextView {
    var onFocusChange: ((Bool) -> Void)?
    var onWidthChange: (() -> Void)?
    /// A focus request that came before the view joined a window.
    var wantsFocus = false
    private weak var previousResponder: NSResponder?
    /// The last responder other than this view that had the window's keyboard. Watched on the window
    /// (`firstResponder` is key-value observable): by the time `becomeFirstResponder` runs, the window no longer names
    /// the responder that resigned.
    private weak var lastOtherResponder: NSResponder?
    private var responderObservation: NSKeyValueObservation?

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted {
            previousResponder = lastOtherResponder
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
        watchFirstResponder(of: window)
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

    /// Gives the keyboard back to the responder the field took it from: only while the field still has it, and only
    /// to a view still shown in this window. `false` when it did not (the caller then picks another owner).
    func restorePreviousFocus() -> Bool {
        guard let window, window.firstResponder === self, let previous = previousResponder else {
            return false
        }
        if let view = previous as? NSView, view.window !== window || view.isHiddenOrHasHiddenAncestor {
            return false
        }
        return window.makeFirstResponder(previous)
    }

    private func watchFirstResponder(of window: NSWindow?) {
        responderObservation = window?.observe(\.firstResponder, options: [.initial, .new]) { [weak self] window, _ in
            MainActor.assumeIsolated {
                self?.noteFirstResponder(window.firstResponder, in: window)
            }
        }
    }

    /// Remembers `responder` as the one to give the keyboard back to. Not this view, not the window itself (nobody had
    /// the keyboard), not a card's field (the amend card hands the keyboard back to this view): those keep the one
    /// before. Behind a field editor, the field it edits. Only a view of this field's own project: every project kept
    /// in the window has a commit field watching the same window, and a hidden project's field must not remember the
    /// shown project's views (review A m6).
    private func noteFirstResponder(_ responder: NSResponder?, in window: NSWindow) {
        guard let responder, responder !== self, responder !== window else { return }
        guard let editor = responder as? NSTextView, editor.isFieldEditor else {
            remember(responder)
            return
        }
        // The field being edited is the field editor's delegate (an NSTextField, typed only as the delegate protocol).
        let edited = editor.delegate as AnyObject?
        if !(edited is FocusOnAppearTextField), let field = edited as? NSResponder {
            remember(field)
        }
    }

    private func remember(_ responder: NSResponder) {
        guard let view = responder as? NSView, let project = projectHost else {
            lastOtherResponder = responder
            return
        }
        if view.isDescendant(of: project) {
            lastOtherResponder = responder
        }
    }

    /// The host of this field's project in a window that keeps several (`ProjectSlotHost`); `nil` in a window that
    /// shows one project alone.
    private var projectHost: NSView? {
        var ancestor = superview
        while let view = ancestor, view.identifier != ProjectSlotHost.hostIdentifier {
            ancestor = view.superview
        }
        return ancestor
    }
}
