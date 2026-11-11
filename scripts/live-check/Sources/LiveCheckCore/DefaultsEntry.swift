import Foundation

/// One `--default <key>=<value>` of `explore`, written into the copy's preferences domain only.
public struct DefaultsEntry: Sendable, Equatable {
    public let key: String
    public let value: DefaultsValue

    public init(key: String, value: DefaultsValue) {
        self.key = key
        self.value = value
    }

    /// `key=value` (split at the first `=`). The key must be non-empty, without whitespace, and must not start with
    /// `-` (which `defaults` would read as an option).
    public static func parse(_ text: String) throws -> DefaultsEntry {
        guard let equals = text.firstIndex(of: "=") else {
            throw UsageError.badDefault("\(text) is not key=value")
        }
        let key = String(text[..<equals])
        guard !key.isEmpty, !key.hasPrefix("-"), key.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
            throw UsageError.badDefault("bad key in \(text)")
        }
        return try DefaultsEntry(key: key, value: DefaultsValue.parse(String(text[text.index(after: equals)...])))
    }

    /// Arguments of `defaults` for this entry in `domain`, e.g. `write com.kite.app.agentcheck key -bool true`.
    public func writeArguments(domain: String) -> [String] {
        ["write", domain, key] + value.arguments
    }
}
