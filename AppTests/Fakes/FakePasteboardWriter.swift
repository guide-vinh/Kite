@testable import Kite

/// Records the strings written to the clipboard (never touches the real pasteboard).
@MainActor
final class FakePasteboardWriter: PasteboardWriting {
    private(set) var written: [String] = []

    func write(_ string: String) {
        written.append(string)
    }
}
