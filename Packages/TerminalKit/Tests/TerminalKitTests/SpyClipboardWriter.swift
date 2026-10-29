@testable import TerminalKit

/// Records clipboard writes instead of touching `NSPasteboard.general`.
@MainActor
final class SpyClipboardWriter: ClipboardWriting {
    private(set) var writes: [String] = []

    func write(_ text: String) {
        writes.append(text)
    }
}
