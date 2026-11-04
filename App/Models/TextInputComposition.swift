import AppKit

/// Whether an input method is composing text (marked text, e.g. Vietnamese Telex or Japanese) in the first
/// responder: Esc then belongs to the input method (it cancels the composition), not to Kite.
enum TextInputComposition {
    @MainActor
    static func isComposing(in responder: NSResponder?) -> Bool {
        (responder as? any NSTextInputClient)?.hasMarkedText() ?? false
    }
}
