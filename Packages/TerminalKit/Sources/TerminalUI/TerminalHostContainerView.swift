import AppKit

/// Container for one terminal tab's session view.
///
/// Sizes the hosted view to its own bounds (autoresizing), so resizing the bottom panel resizes the terminal.
/// Reports whether the window's first responder is the hosted view or one of its descendants (KVO on
/// `NSWindow.firstResponder`), and makes the hosted view first responder when its tab becomes visible.
public final class TerminalHostContainerView: NSView {
    /// Called on the main actor whenever the hosted view gains or loses keyboard focus.
    var onFocusChange: ((Bool) -> Void)?
    /// Asked before the hosted view takes the keyboard on its own: `false` while a card of the window is open.
    var mayTakeFocus: @MainActor () -> Bool = { true }

    private(set) var hostedView: NSView?
    private var firstResponderObservation: NSKeyValueObservation?
    private var isVisibleTab = false
    private var wantsFocus = false
    private var lastReportedFocus: Bool?

    /// Shows `view` (swapping out a previous one) and applies the tab's visibility.
    func update(hostedView view: NSView?, isSelected: Bool) {
        let viewChanged = host(view, isSelected: isSelected)
        if !isSelected {
            releaseFocus()
        }
        isHidden = !isSelected
        if isSelected, viewChanged || !isVisibleTab {
            requestFocus()
        }
        isVisibleTab = isSelected
        reportFocus()
    }

    /// Follows the new window's first responder, to report focus changes.
    override public func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        firstResponderObservation = window?.observe(\.firstResponder, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.reportFocus()
            }
        }
        if wantsFocus {
            requestFocus()
        }
        reportFocus()
    }

    /// Returns `true` when the hosted view changed.
    private func host(_ view: NSView?, isSelected: Bool) -> Bool {
        guard hostedView !== view else {
            // Taken by another container meanwhile and shown here again: brought back. Only when this container shows
            // it: a hidden one's late update (the editor area's container while its tab moves back to the panel)
            // would take it from the container that shows it now and leave that one blank (LIVEFREE).
            if let view, isSelected, view.superview !== self {
                adopt(view)
            }
            return false
        }
        // The view may have moved to another container since (a terminal moved between the panel and the editor
        // area): only a view this container still holds is taken out, never one shown elsewhere now.
        if let previous = hostedView, previous.superview === self {
            previous.removeFromSuperview()
        }
        hostedView = view
        if let view {
            adopt(view)
        }
        return true
    }

    /// Makes `view` this container's subview at its size (AppKit takes it out of any other superview first).
    private func adopt(_ view: NSView) {
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view)
        // The failed-command marks (brief 49 P4) are drawn in the content padding left of the terminal view.
        clipsToBounds = false
    }

    /// Makes the hosted view first responder now, or as soon as this container is in a window. Not while the
    /// container is hidden by an ancestor (the Terminal tool window hidden): keys would go to an invisible terminal.
    /// Not while a card is open either (`mayTakeFocus`): the card keeps the keyboard.
    private func requestFocus() {
        guard let window, let hostedView else {
            wantsFocus = true
            return
        }
        wantsFocus = false
        guard !isHiddenOrHasHiddenAncestor, mayTakeFocus() else {
            return
        }
        window.makeFirstResponder(hostedView)
    }

    /// Gives up the keyboard before this container hides. Left to AppKit, hiding walks the key view loop for a new
    /// first
    /// responder, and `acceptsFirstResponder` on an `NSHostingView` reads the view graph that is running this very
    /// update: AttributeGraph logs a cycle and the answer cannot be trusted.
    private func releaseFocus() {
        guard let window, let responder = window.firstResponder as? NSView, responder.isDescendant(of: self) else {
            return
        }
        window.makeFirstResponder(nil)
    }

    private func reportFocus() {
        let isFocused: Bool = if let hostedView, let responder = window?.firstResponder as? NSView {
            responder.isDescendant(of: hostedView)
        } else {
            false
        }
        guard isFocused != lastReportedFocus else {
            return
        }
        lastReportedFocus = isFocused
        onFocusChange?(isFocused)
    }
}
