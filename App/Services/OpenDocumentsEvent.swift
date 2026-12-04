import Foundation

/// The files and folders of an "open documents" Apple event (Finder's "Open With", a drop on the Dock icon,
/// `open -a Kite <item>`), read by `KiteAppDelegate`'s own handler: its direct object is one file URL or a list of
/// them. Pure: reads the descriptor only.
enum OpenDocumentsEvent {
    /// The event's file URLs in order; items that are no file URL are skipped.
    static func fileURLs(in event: NSAppleEventDescriptor) -> [URL] {
        guard let items = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject)) else {
            return []
        }
        guard items.numberOfItems > 0 else {
            return items.fileURLValue.map { [$0] } ?? []
        }
        // Apple event lists are indexed from 1.
        return (1 ... items.numberOfItems).compactMap { items.atIndex($0)?.fileURLValue }
    }
}
