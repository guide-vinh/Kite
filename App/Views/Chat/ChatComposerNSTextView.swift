import AppKit

/// The Chat composer's text view (CHATSEND): its keys follow `ChatComposerKeyAction` (↩ and ⌘↩ send, ⇧↩ / ⌥↩ add a
/// line, ⌘. stops, Esc does nothing), every other key is the text view's. While an input method composes, every key is
/// the input method's. A focus request made before the view joined a window is kept until it does.
final class ChatComposerNSTextView: NSTextView {
    var onAction: ((ChatComposerKeyAction) -> Void)?
    var onWidthChange: (() -> Void)?
    /// A focus request that came before the view joined a window.
    var wantsFocus = false

    override func keyDown(with event: NSEvent) {
        let action = ChatComposerKeyAction.action(
            key: event.charactersIgnoringModifiers?.first, flags: event.modifierFlags, hasMarkedText: hasMarkedText()
        )
        switch action {
        case .send, .stop:
            onAction?(action)
        case .newline:
            insertNewlineIgnoringFieldEditor(nil)
        case .ignore:
            return
        case .passThrough:
            super.keyDown(with: event)
        }
    }

    /// ⌘↩ and ⌘. reach the window as key equivalents first: taken here only while this view has the keyboard.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self else {
            return super.performKeyEquivalent(with: event)
        }
        let action = ChatComposerKeyAction.action(
            key: event.charactersIgnoringModifiers?.first, flags: event.modifierFlags, hasMarkedText: hasMarkedText()
        )
        guard action == .send || action == .stop else {
            return super.performKeyEquivalent(with: event)
        }
        onAction?(action)
        return true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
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
