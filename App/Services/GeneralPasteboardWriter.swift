import AppKit

/// `PasteboardWriting` backed by the general pasteboard (plain text only).
struct GeneralPasteboardWriter: PasteboardWriting {
    @MainActor
    func write(_ string: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }
}
