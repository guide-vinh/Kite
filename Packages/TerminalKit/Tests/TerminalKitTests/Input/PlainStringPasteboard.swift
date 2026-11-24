import AppKit

/// The pasteboard types one plain-string write gives (Copy's own write: `clearContents` then `setString`), which
/// AppKit reports with its legacy string alias. Copy on select must write exactly these, nothing richer.
@MainActor
enum PlainStringPasteboard {
    static var types: [NSPasteboard.PasteboardType]? {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.plain.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("x", forType: .string)
        return pasteboard.types
    }
}
