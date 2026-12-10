import Foundation
@testable import Kite

/// Records the strings and files written to the clipboard (never touches the real pasteboard).
@MainActor
final class FakePasteboardWriter: PasteboardWriting {
    private(set) var written: [String] = []

    /// The files on this fake clipboard: the last `write(fileURLs:)`, or set by a test as a Finder Copy.
    var files: [URL] = []

    func write(_ string: String) {
        written.append(string)
        files = []
    }

    func write(fileURLs urls: [URL]) {
        files = urls
    }

    func fileURLs() -> [URL] {
        files
    }
}
