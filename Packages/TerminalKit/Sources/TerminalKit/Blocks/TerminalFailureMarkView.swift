import AppKit

/// The failed-command marks of one terminal view (brief 49 Peer 4, FR-TERM-24), shared by both engines: a red bar
/// (`NSColor.systemRed`, which follows light, dark and Increase Contrast) next to the prompt row of each command whose
/// exit status is not 0, with the tooltip "Exit status N".
///
/// Placed in the padding left of the terminal's first column (`TerminalFailureMarkLayout`), so it never covers text:
/// on SwiftTerm a subview of the terminal view, which does not clip it (`place(in:)`); on the Kite engine beside its
/// grid view in the grid's superview (`place(beside:)`), since the grid clips its own drawing. The owner passes the
/// marks of the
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

    /// Its own layer, redrawn only when the marks or its size change (`show`, `place`), not on every display pass of
    /// the terminal beside it.
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    /// Placed beside `view`, left of its first column, in `view`'s superview (behind `view`), as tall as `view`; taken
    /// out while `view` has no superview. For the Kite engine's grid view: a subview of it outside its bounds is never
    /// drawn (step 49 fix round 1, found by `TerminalFailureMarkSnapshotTests`' pixel check).
    func place(beside view: NSView) {
        guard let host = view.superview else {
            removeFromSuperview()
            return
        }
        if superview !== host {
            host.clipsToBounds = false
            host.addSubview(self, positioned: .below, relativeTo: view)
        }
        let width = TerminalFailureMarkLayout.gutterWidth
        let frame = CGRect(x: view.frame.minX - width, y: view.frame.minY, width: width, height: view.frame.height)
        if self.frame != frame {
            self.frame = frame
            needsDisplay = true
        }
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
            // A layer-backed view is not redrawn on a resize by itself: marks shown while the terminal had no height
            // yet (the Kite engine's first frame) would stay drawn into an empty strip.
            needsDisplay = true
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
