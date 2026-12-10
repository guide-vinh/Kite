import AppKit

/// `PasteboardWriting` backed by the general pasteboard (plain text only), or by the named pasteboard the live-check
/// copy keeps (`AppEnvironment.clipboardName(bundle:)`), the one its editor and terminal paste from: the tree's Copy
/// Path then reaches that editor and never replaces the person's clipboard (FIXBASICS8, f03 F23).
struct GeneralPasteboardWriter: PasteboardWriting {
    /// `nil`: the general pasteboard.
    let name: String?

    init(name: String? = nil) {
        self.name = name
    }

    @MainActor
    func write(_ string: String) {
        let pasteboard = name.map { NSPasteboard(name: NSPasteboard.Name($0)) } ?? .general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }
}
