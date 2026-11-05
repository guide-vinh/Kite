import AppKit
import TerminalCore

/// Paste (TE-IN-11, view side): the pasteboard's text through `PasteEncoder`, bracketed when the program set mode
/// 2004. No size cap or multi-line confirmation yet (T11 / Q11).
extension TerminalGridView: NSUserInterfaceValidations {
    @objc func paste(_: Any?) {
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
            return
        }
        send(PasteEncoder.encode(text, bracketed: engine.modes.bracketedPaste))
    }

    /// Paste is enabled only when the pasteboard has text; the view handles no other validated action yet.
    func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        guard item.action == #selector(paste(_:)) else {
            return false
        }
        return pasteboard.availableType(from: [.string]) != nil
    }
}
