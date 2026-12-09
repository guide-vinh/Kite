import AppKit

/// The Chat composer's text view (CHATSEND): its keys follow `ChatComposerKeyAction` (↩ and ⌘↩ send, ⇧↩ / ⌥↩ add a
/// line, ⌘. stops, Esc does nothing), every other key is the text view's. While an input method composes, every key is
/// the input method's. A focus request made before the view joined a window is kept until it does.
///
/// Images (CHATIMAGE): ⌘V and a drop offer their pasteboard to `onImages` first (`ChatImagePasteboardReader`); what
/// holds no image is pasted or dropped as text, as before.
final class ChatComposerNSTextView: NSTextView {
    var onAction: ((ChatComposerKeyAction) -> Void)?
    /// Takes the images of a pasteboard; `false` when it holds none.
    var onImages: ((NSPasteboard) -> Bool)?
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

    override func paste(_ sender: Any?) {
        if pasteImages(from: .general) {
            return
        }
        super.paste(sender)
    }

    /// The images of `pasteboard` join the composer; `false` when it holds none. The live check's hook pastes from a
    /// private pasteboard through this, never the general one.
    @discardableResult
    func pasteImages(from pasteboard: NSPasteboard) -> Bool {
        onImages?(pasteboard) == true
    }

    /// Paste is enabled for an image alone, which a plain-text view would not take.
    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(paste(_:)), ChatImagePasteboardReader.hasImage(.general) {
            return isEditable
        }
        return super.validateUserInterfaceItem(item)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        if pasteImages(from: sender.draggingPasteboard) {
            return true
        }
        return super.performDragOperation(sender)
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
