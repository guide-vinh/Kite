import AppKit

/// `PasteboardWriting` backed by the general pasteboard (text and file URLs), or by the named pasteboard the live-check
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
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    @MainActor
    func write(fileURLs urls: [URL]) {
        pasteboard.clearContents()
        pasteboard.writeObjects(urls.map { $0 as NSURL })
    }

    @MainActor
    func fileURLs() -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        return (pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL]) ?? []
    }

    @MainActor
    private var pasteboard: NSPasteboard {
        name.map { NSPasteboard(name: NSPasteboard.Name($0)) } ?? .general
    }
}
