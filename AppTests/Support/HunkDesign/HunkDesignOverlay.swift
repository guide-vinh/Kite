import AppKit
import CoreKit
import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// Places the HUNKS prototypes over a real diff tab for the design renders: each hunk header row of the diff's last
/// column (the only one in unified, the new side in split) gets the option's actions, at the place the wiring will
/// draw them. Rows are found from the same `DiffRowBuilder` document and `DiffMetrics` the view lays out with.
@MainActor
struct HunkDesignOverlay {
    let window: NSWindow
    let theme: ThemeID
    let scale: UIScale
    let locale: Locale
    let metrics: DiffMetrics

    static let containerClassName = "DiffContainerView"

    /// Adds `option`'s actions to every hunk header; hunk `focused` shows the pointer / keyboard-focus state.
    func addHeaderActions(
        _ option: HunkDesignOption,
        hunks: [GitDiffHunk],
        style: DiffViewStyle,
        isStaged: Bool,
        focused: Int = 0
    ) throws {
        let column = try lastColumn()
        let document = DiffRowBuilder.document(hunks: hunks, language: .swift)
        let rows = style == .split ? document.splitNew.hunkRows : document.unified.hunkRows
        for (index, row) in rows.enumerated() where index < hunks.count {
            let top = CGFloat(row - index) * metrics.rowHeight + CGFloat(index) * metrics.hunkRowHeight
            let actions = HunkHeaderActionsPrototype(option: option, isStaged: isStaged, isFocused: index == focused)
            // The header text starts at the document's x 0; the overlay starts at the visible left edge (the gutter
            // sits at negative x).
            let gutter = -column.contentView.documentVisibleRect.minX
            let lead = option == .inlineLinks ? gutter + headerTextWidth(hunks[index]) : nil
            add(placed(actions, lead: lead), over: column, top: top, height: metrics.hunkRowHeight)
        }
    }

    /// The discard card over the whole window, as the file discard card sits.
    func addDiscardCard(_ hunk: GitDiffHunk, fileName: String) throws {
        let content = try #require(window.contentView)
        let frameView = try #require(content.superview)
        let card = QuickOpenCard(accessibilityLabel: HunkDesignText(locale: locale).discardTitle, dismiss: {}) {
            HunkDiscardCardPrototype(hunk: hunk, fileName: fileName)
        }
        let host = NSHostingView(rootView: environment(card))
        host.frame = content.frame
        frameView.addSubview(host)
        host.layoutSubtreeIfNeeded()
    }

    private func placed(_ actions: HunkHeaderActionsPrototype, lead: CGFloat?) -> some View {
        HStack(spacing: 0) {
            if let lead {
                actions.padding(.leading, lead + scale.length(HunkDesignLayout.linkLead))
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                actions.padding(.trailing, scale.length(HunkDesignLayout.trailingInset))
            }
        }
    }

    private func environment(_ view: some View) -> some View {
        view
            .environment(\.palette, Palette(theme: theme))
            .environment(\.uiScale, scale)
            .environment(\.locale, locale)
    }

    /// Adds `view` as a subview of the column's document view (an AppKit view: a subview of the window's SwiftUI
    /// content view is not drawn into the capture), over the visible width of the row at `top`.
    private func add(_ view: some View, over column: NSScrollView, top: CGFloat, height: CGFloat) {
        guard let document = column.documentView else { return }
        let visible = column.contentView.documentVisibleRect
        let y = document.isFlipped ? top : document.bounds.height - top - height
        let host = NSHostingView(rootView: environment(view.frame(height: height)))
        host.frame = NSRect(x: visible.minX, y: y, width: visible.width, height: height)
        document.addSubview(host)
        host.layoutSubtreeIfNeeded()
    }

    /// The `@@ -a,b +c,d @@ heading` text's width in the header font (as `DiffRowRenderer` draws it).
    private func headerTextWidth(_ hunk: GitDiffHunk) -> CGFloat {
        let range = "@@ -\(hunk.oldStart),\(hunk.oldCount) +\(hunk.newStart),\(hunk.newCount) @@"
        let text = hunk.heading.isEmpty ? range : "\(range) \(hunk.heading)"
        let font = NSFont.monospacedSystemFont(ofSize: metrics.hunkFontSize, weight: .medium)
        return ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }

    private func lastColumn() throws -> NSScrollView {
        let content = try #require(window.contentView?.superview ?? window.contentView)
        let container = try #require(Self.find(Self.containerClassName, under: content), "no diff container")
        return try #require(container.subviews.compactMap { $0 as? NSScrollView }.last, "no diff column")
    }

    private static func find(_ className: String, under view: NSView) -> NSView? {
        if String(describing: type(of: view)) == className {
            return view
        }
        for child in view.subviews {
            if let found = find(className, under: child) {
                return found
            }
        }
        return nil
    }
}
