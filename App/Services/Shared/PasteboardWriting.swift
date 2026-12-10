import Foundation

/// Puts text on the clipboard ("Copy Path", "Copy Relative Path"), and files: the tree's ⌘C and ⌘V (BASICS3 F17).
protocol PasteboardWriting: Sendable {
    @MainActor
    func write(_ string: String)
    /// Puts `urls` on the clipboard as files, as Finder's Copy does.
    @MainActor
    func write(fileURLs urls: [URL])
    /// The files on the clipboard (a Finder Copy, the tree's ⌘C); `[]` when it holds none.
    @MainActor
    func fileURLs() -> [URL]
}
