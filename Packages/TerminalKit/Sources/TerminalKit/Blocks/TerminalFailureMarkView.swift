import AppKit

/// The failed-command marks of one terminal view (brief 49 Peer 4, FR-TERM-24), shared by both engines: a red bar
/// (`NSColor.systemRed`, which follows light, dark and Increase Contrast) next to the prompt row of each command whose
/// exit status is not 0, with the tooltip "Exit status N".
///
/// A subview of the terminal view placed in the padding left of its first column (`TerminalFailureMarkLayout`), so it
/// never covers text; the terminal view does not clip it (`clipsToBounds = false`). The owner passes the marks of the
/// rows it shows (view rows, top row 0) after each output, scroll and resize; the view redraws only when they change.
/// It takes no clicks (`hitTest` returns nil).
@MainActor
final class TerminalFailureMarkView: NSView {
    /// One mark: the view row of the prompt and its command's exit status.
    struct Mark: Equatable {
        let row: Int
        let exitStatus: Int32
    }

    private(set) var marks: [Mark] = []
    private(set) var rowHeight: CGFloat = 0
    /// The tooltip strings, one per mark: AppKit does not retain a tooltip's owner, so they are kept here.
    private var toolTipOwners: [NSString] = []

    override var isFlipped: Bool {
        true
    }

    /// Placed in `superview`'s left padding, as tall as `superview`, behind its other subviews (it overlaps none of
    /// them; the overlay scroller and the cursor overlay stay the topmost).
    func place(in superview: NSView) {
        if self.superview !== superview {
            superview.clipsToBounds = false
            superview.addSubview(self, positioned: .below, relativeTo: nil)
        }
        let width = TerminalFailureMarkLayout.gutterWidth
        let frame = CGRect(x: -width, y: 0, width: width, height: superview.bounds.height)
        if self.frame != frame {
            self.frame = frame
        }
    }

    /// Shows `marks` with rows `rowHeight` points tall; redraws and rebuilds the tooltips only when they changed.
    func show(_ marks: [Mark], rowHeight: CGFloat) {
        guard marks != self.marks || rowHeight != self.rowHeight else {
            return
        }
        self.marks = marks
        self.rowHeight = rowHeight
        isHidden = marks.isEmpty
        rebuildToolTips()
        needsDisplay = true
    }

    /// The bar of `mark`, in this view's (flipped) coordinates.
    func barRect(for mark: Mark) -> CGRect {
        let layout = TerminalFailureMarkLayout.self
        return CGRect(
            x: bounds.width - layout.barInset - layout.barWidth,
            y: CGFloat(mark.row) * rowHeight + layout.barVerticalInset,
            width: layout.barWidth,
            height: max(rowHeight - 2 * layout.barVerticalInset, 0)
        )
    }

    /// The row strip of `mark` across the gutter (its tooltip area).
    func rowRect(for mark: Mark) -> CGRect {
        CGRect(x: 0, y: CGFloat(mark.row) * rowHeight, width: bounds.width, height: rowHeight)
    }

    /// The tooltip of the mark at `point` (this view's coordinates), or nil off every mark.
    func toolTip(at point: CGPoint) -> String? {
        guard let mark = marks.first(where: { rowRect(for: $0).contains(point) }) else {
            return nil
        }
        return TerminalBlockStrings.failureTooltip(exitStatus: mark.exitStatus)
    }

    override func draw(_: NSRect) {
        NSColor.systemRed.setFill()
        let radius = TerminalFailureMarkLayout.barCornerRadius
        for mark in marks {
            NSBezierPath(roundedRect: barRect(for: mark), xRadius: radius, yRadius: radius).fill()
        }
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        rebuildToolTips()
    }

    /// One tooltip rect per mark; its owner is the string itself (AppKit shows a non-`NSViewToolTipOwner` owner's
    /// description).
    private func rebuildToolTips() {
        removeAllToolTips()
        toolTipOwners = marks.map { TerminalBlockStrings.failureTooltip(exitStatus: $0.exitStatus) as NSString }
        for (mark, owner) in zip(marks, toolTipOwners) {
            _ = addToolTip(rowRect(for: mark), owner: owner, userData: nil)
        }
    }
}
