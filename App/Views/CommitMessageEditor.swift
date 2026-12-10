import AppKit
import SwiftUI

/// The commit message's text (git spec §6): an AppKit text view, because the summary and the body differ in size and
/// the summary gets a dotted underline past 72 characters. It edits `CommitViewModel.draft` and reports the height its
/// text needs; `CommitMessageField` decides how much of that it gets.
struct CommitMessageEditor: NSViewRepresentable {
    let viewModel: CommitViewModel
    /// Read here, so that a change updates the text view: `updateNSView` itself is not observed.
    let draft: String
    let isEditable: Bool
    let wantsFocus: Bool
    /// The message is taller than the field (`CommitMessageField`): only then is there a vertical scroller.
    let showsScroller: Bool
    let theme: ThemeID
    let onContentHeight: (CGFloat) -> Void
    /// Esc: focus the editor; `false` when there is none.
    let escape: () -> Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = showsScroller
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        let textView = CommitTextView()
        textView.drawsBackground = false
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = .width
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = 0
        let locale = context.environment.locale
        textView.setAccessibilityLabel(
            GitCommitText.placeholder(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        )
        textView.delegate = context.coordinator
        let coordinator = context.coordinator
        textView.onFocusChange = { [weak coordinator] in coordinator?.viewModel.isFieldFocused = $0 }
        textView.onWidthChange = { [weak coordinator] in coordinator?.reportHeight() }
        scrollView.documentView = textView
        coordinator.textView = textView
        viewModel.returnFieldFocus = { [weak textView] in
            textView?.restorePreviousFocus() ?? false
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        if scrollView.hasVerticalScroller != showsScroller {
            scrollView.hasVerticalScroller = showsScroller
        }
        let coordinator = context.coordinator
        coordinator.viewModel = viewModel
        coordinator.onContentHeight = onContentHeight
        coordinator.escape = escape
        coordinator.look = CommitTextLook(scale: context.environment.uiScale, theme: theme)
        coordinator.update(draft: draft, isEditable: isEditable, wantsFocus: wantsFocus)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var viewModel: CommitViewModel
        var onContentHeight: ((CGFloat) -> Void)?
        var escape: (() -> Bool)?
        var look: CommitTextLook?
        weak var textView: CommitTextView?
        private var styledLook: CommitTextLook?
        private var reportedHeight: CGFloat?

        init(viewModel: CommitViewModel) {
            self.viewModel = viewModel
        }

        func update(draft: String, isEditable: Bool, wantsFocus: Bool) {
            guard let textView, let look else { return }
            textView.isEditable = isEditable
            textView.textContainerInset = look.inset
            textView.insertionPointColor = look.textColor
            let textChanged = textView.string != draft
            if textChanged, !textView.hasMarkedText() {
                textView.string = draft
            }
            if textChanged || styledLook != look {
                style(textView, look: look)
            }
            if wantsFocus {
                takeFocus(textView)
            }
        }

        func textDidChange(_: Notification) {
            guard let textView, let look else { return }
            viewModel.draft = textView.string
            if !textView.hasMarkedText() {
                style(textView, look: look)
            }
        }

        /// Tab leaves the field, as in any form; Esc goes back to the editor.
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertTab(_:)):
                textView.window?.selectNextKeyView(nil)
            case #selector(NSResponder.insertBacktab(_:)):
                textView.window?.selectPreviousKeyView(nil)
            case #selector(NSResponder.cancelOperation(_:)):
                return !textView.hasMarkedText() && escape?() == true
            default:
                return false
            }
            return true
        }

        /// Deferred: the height is `@State` of a view that may be in its update right now.
        func reportHeight() {
            guard let textView, let manager = textView.layoutManager, let container = textView.textContainer else {
                return
            }
            manager.ensureLayout(for: container)
            let height = manager.usedRect(for: container).height + 2 * textView.textContainerInset.height
            guard height != reportedHeight else { return }
            reportedHeight = height
            Task { @MainActor [onContentHeight] in
                onContentHeight?(height)
            }
        }

        private func style(_ textView: NSTextView, look: CommitTextLook) {
            styledLook = look
            look.apply(to: textView, metrics: viewModel.metrics)
            reportHeight()
        }

        /// Deferred for the same reason: taking the keyboard changes `isFieldFocused`.
        private func takeFocus(_ textView: CommitTextView) {
            textView.wantsFocus = textView.window == nil
            Task { @MainActor [weak textView, viewModel] in
                textView?.window?.makeFirstResponder(textView)
                viewModel.fieldTookFocus()
            }
        }
    }
}
