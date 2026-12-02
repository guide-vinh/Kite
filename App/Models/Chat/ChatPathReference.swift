import Foundation

/// A path as written in a chat row, with an optional `:line` or `:line:column` suffix (`Sources/A.swift:48`). Pure.
struct ChatPathReference: Equatable, Sendable {
    let path: String
    let line: Int?

    /// Splits `text` into a path and a trailing line number; nil when it cannot be a path (empty, has a newline, or
    /// is a URL with a scheme other than `file`).
    init?(_ text: String) {
        var trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !trimmed.contains("\n"), !Self.hasForeignScheme(trimmed) else {
            return nil
        }
        if trimmed.hasPrefix("file://"), let url = URL(string: trimmed), url.isFileURL {
            trimmed = url.path(percentEncoded: false)
        }
        var parts = trimmed.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        var numbers: [Int] = []
        while parts.count > 1, let last = parts.last, let number = Int(last), number > 0 {
            numbers.insert(number, at: 0)
            parts.removeLast()
        }
        let path = parts.joined(separator: ":")
        guard !path.isEmpty, numbers.count <= 2 else {
            return nil
        }
        self.path = path
        line = numbers.first
    }

    private static func hasForeignScheme(_ text: String) -> Bool {
        guard let colon = text.firstIndex(of: ":"), text[colon...].hasPrefix("://") else {
            return false
        }
        return !text.hasPrefix("file://")
    }
}
