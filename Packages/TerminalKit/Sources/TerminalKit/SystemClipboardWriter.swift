import AppKit

/// Writes to the general pasteboard. Only reached when the policy is `.allow`.
@MainActor
public struct SystemClipboardWriter: ClipboardWriting {
    public init() {}

    public func write(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
