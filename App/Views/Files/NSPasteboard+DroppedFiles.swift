import AppKit

extension NSPasteboard {
    /// The files and folders a drag carries, by path (Finder may hand over file reference URLs).
    func droppedFileURLs() -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        return urls.map { ($0 as NSURL).filePathURL ?? $0 }
    }
}
