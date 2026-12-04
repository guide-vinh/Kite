import AppKit
import SwiftUI

/// The Chat composer's text (CHATSEND): an AppKit text view, so ↩ sends while ⇧↩ adds a line and an input method's
/// composition is never sent half-typed. It edits `ChatComposerViewModel.draft` and reports its height, one line at
/// least and `Limits.chatComposerMaxLines` lines at most; past that the text scrolls.
struct ChatComposerEditor: NSViewRepresentable {
    let composer: ChatComposerViewModel
    /// Read here, so that a change updates the text view: `updateNSView` itself is not observed.
    let draft: String
    let focusRequest: Int
    let theme: ThemeID
    let onAction: (ChatComposerKeyAction) -> Void
    let onHeight: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(composer: composer)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        let textView = ChatComposerNSTextView()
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
        textView.textContainerInset = .zero
        let locale = context.environment.locale
        textView.setAccessibilityLabel(
            ChatComposerText.label(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        )
        textView.delegate = context.coordinator
        let coordinator = context.coordinator
        textView.onWidthChange = { [weak coordinator] in coordinator?.reportHeight() }
        scrollView.documentView = textView
        coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.composer = composer
        coordinator.onAction = onAction
        coordinator.onHeight = onHeight
        let scale = context.environment.uiScale
        let font = NSFont.systemFont(ofSize: scale.textSize(Typography.chatBody.size))
        coordinator.update(draft: draft, font: font, color: KiteTheme.nsColor(.label, theme: theme))
        coordinator.takeFocusIfRequested(focusRequest)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var composer: ChatComposerViewModel
        var onAction: ((ChatComposerKeyAction) -> Void)?
        var onHeight: ((CGFloat) -> Void)?
        weak var textView: ChatComposerNSTextView? {
            didSet {
                textView?.onAction = { [weak self] in self?.onAction?($0) }
                textView?.onImages = { [weak self] pasteboard in
                    self?.composer.take(ChatImagePasteboardReader.read(pasteboard)) ?? false
                }
            }
        }

        private var font: NSFont?
        private var reportedHeight: CGFloat?
        private var handledFocusRequest = 0

        init(composer: ChatComposerViewModel) {
            self.composer = composer
        }

        func update(draft: String, font: NSFont, color: NSColor) {
            guard let textView else { return }
            if textView.string != draft, !textView.hasMarkedText() {
                textView.string = draft
            }
            if self.font != font || textView.textColor != color {
                self.font = font
                textView.font = font
                textView.textColor = color
                textView.insertionPointColor = color
                textView.typingAttributes = [.font: font, .foregroundColor: color]
            }
            reportHeight()
        }

        func textDidChange(_: Notification) {
            guard let textView else { return }
            composer.draft = textView.string
            reportHeight()
        }

        /// Takes the keyboard once per request (the Chat opened); deferred, as the view may be in its update now.
        func takeFocusIfRequested(_ request: Int) {
            guard request > handledFocusRequest, let textView else { return }
            handledFocusRequest = request
            guard textView.window != nil else {
                textView.wantsFocus = true
                return
            }
            Task { @MainActor [weak textView] in
                textView?.window?.makeFirstResponder(textView)
            }
        }

        /// The text's height between one line and the most lines; deferred, as the height is `@State` of a view that
        /// may be in its update right now.
        func reportHeight() {
            guard let textView, let manager = textView.layoutManager, let container = textView.textContainer,
                  let font = font ?? textView.font
            else {
                return
            }
            manager.ensureLayout(for: container)
            let line = manager.defaultLineHeight(for: font)
            let used = manager.usedRect(for: container).height
            let height = min(max(used, line), line * CGFloat(Limits.chatComposerMaxLines)).rounded(.up)
            guard height != reportedHeight else { return }
            reportedHeight = height
            Task { @MainActor [onHeight] in
                onHeight?(height)
            }
        }
    }
}
