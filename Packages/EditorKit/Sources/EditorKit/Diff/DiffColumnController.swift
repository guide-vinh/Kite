import AppKit

/// One scrolling column: a scroll view holding a `DiffColumnView`, its ruler and its find bar.
@MainActor
final class DiffColumnController {
    let scrollView: NSScrollView
    let view: DiffColumnView
    let gutter: DiffGutterView
    private let finder = NSTextFinder()
    private let ownsFinder: Bool
    private var matchesObservation: NSKeyValueObservation?

    /// `ownsFinder` is false for a split column: both share a `DiffSplitFinder`, which finds in both.
    init(numbers: DiffGutterView.Numbers, configuration: DiffViewConfiguration, ownsFinder: Bool = true) {
        self.ownsFinder = ownsFinder
        scrollView = EditorViewFactory.makeScrollView()
        let view = DiffColumnView(configuration: configuration)
        self.view = view
        gutter = DiffGutterView(scrollView: scrollView, numbers: numbers) { [weak view] in view }
        gutter.setAccessibilityLabel(EditorStrings.lineNumbers)
        scrollView.documentView = view
        scrollView.verticalRulerView = gutter
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true
        scrollView.contentView.postsBoundsChangedNotifications = true
        if ownsFinder {
            attachFinder()
        }
        apply(configuration)
    }

    private func attachFinder() {
        finder.client = view
        finder.findBarContainer = scrollView
        finder.isIncrementalSearchingEnabled = true
        finder.incrementalSearchingShouldDimContentView = false
        view.textFinder = finder
        matchesObservation = finder.observe(\.incrementalMatchRanges) { [weak self] _, _ in
            Task { @MainActor in // The finder searches in the background, and may report from there.
                self?.matchesChanged()
            }
        }
    }

    /// As `DiffSplitFinder.detachFinder`, for the column's own finder: it outlives the column when a search is running.
    func detachFinder() {
        guard ownsFinder else {
            return
        }
        finder.client = nil
        finder.findBarContainer = nil
        matchesObservation = nil
    }

    /// Shows `column`, keeping the scroll position. The finder drops its matches on new text and searches again only
    /// when asked, which gives its bar the keyboard: so only while the bar has it. With the keyboard in the lines the
    /// finder has already ended its marking (measured).
    func show(_ column: DiffColumn) {
        let origin = scrollOrigin
        view.show(column)
        scroll(to: origin)
        gutter.needsDisplay = true
        if ownsFinder, scrollView.isFindBarVisible, view.window?.firstResponder !== view {
            finder.performAction(.showFindInterface)
        }
    }

    private func matchesChanged() {
        view.showMatches(scrollView.isFindBarVisible ? finder.incrementalMatchRanges.map(\.rangeValue) : [])
    }

    func apply(_ configuration: DiffViewConfiguration) {
        view.configure(configuration)
        gutter.applyMetrics(configuration.metrics)
        scrollView.backgroundColor = NSColor(configuration.syntax.background)
        gutter.needsDisplay = true
    }

    /// Whether the window's first responder is this column or its find bar.
    var hasKeyboardFocus: Bool {
        guard let responder = view.window?.firstResponder as? NSView else {
            return false
        }
        return responder.isDescendant(of: scrollView)
    }

    /// Whether a line reaches past the pane's trailing edge (the clip view runs under the ruler).
    var isCuttingLines: Bool {
        let clip = scrollView.contentView
        return view.frame.width > clip.bounds.width - clip.contentInsets.left
    }

    /// The first row at least partly visible.
    var topRow: Int {
        view.geometry.row(at: scrollView.contentView.bounds.minY + scrollView.contentView.contentInsets.top)
    }

    /// The scroll position, measured from the content's leading edge (`NSClipView+LeadingOrigin`: the clip view runs
    /// under the ruler).
    var scrollOrigin: CGPoint {
        scrollView.contentView.leadingOrigin
    }

    /// Puts document position `y` at the top of what is visible: under the find bar while it shows.
    func scrollTop(to y: CGFloat) {
        scroll(to: CGPoint(x: scrollOrigin.x, y: y - scrollView.contentView.contentInsets.top))
    }

    /// How far above the content this column may scroll: the find bar's height, here or in the column beside it.
    var topInset: CGFloat {
        scrollView.contentView.contentInsets.top
    }

    /// Scrolls to `origin`, kept inside the content. The room above it is `topInset`, or `levelWith` when more: a
    /// column stays level with the one beside it while that one's find bar pushes its rows down.
    func scroll(to origin: CGPoint, levelWith inset: CGFloat = 0) {
        let clip = scrollView.contentView
        let top = -max(topInset, inset)
        let y = min(max(top, origin.y), max(top, view.frame.height - clip.bounds.height))
        clip.scroll(toLeadingOrigin: CGPoint(x: origin.x, y: y))
        gutter.needsDisplay = true
    }
}
