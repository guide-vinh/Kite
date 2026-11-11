import Foundation

/// A typed value for `defaults write <copy domain> <key> -bool|-int|-string <value>`.
public enum DefaultsValue: Sendable, Equatable {
    case bool(Bool)
    case int(Int)
    case string(String)

    /// The type flag and the value, as `defaults write` takes them.
    public var arguments: [String] {
        switch self {
        case let .bool(value): ["-bool", value ? "true" : "false"]
        case let .int(value): ["-int", String(value)]
        case let .string(value): ["-string", value]
        }
    }

    /// `bool:` accepts true/false/yes/no/1/0; `int:` a whole number; `string:` anything. Without a prefix: `true`/
    /// `false` are booleans, a whole number is an int, anything else a string.
    public static func parse(_ text: String) throws -> DefaultsValue {
        if let rest = text.dropPrefix("bool:") {
            guard let value = boolValue(rest) else { throw UsageError.badDefault("\(text) is not a boolean") }
            return .bool(value)
        }
        if let rest = text.dropPrefix("int:") {
            guard let value = Int(rest) else { throw UsageError.badDefault("\(text) is not a whole number") }
            return .int(value)
        }
        if let rest = text.dropPrefix("string:") {
            return .string(rest)
        }
        switch text {
        case "true": return .bool(true)
        case "false": return .bool(false)
        default: return Int(text).map(DefaultsValue.int) ?? .string(text)
        }
    }

    private static func boolValue(_ text: String) -> Bool? {
        switch text.lowercased() {
        case "true", "yes", "1": true
        case "false", "no", "0": false
        default: nil
        }
    }
}

private extension String {
    func dropPrefix(_ prefix: String) -> String? {
        hasPrefix(prefix) ? String(dropFirst(prefix.count)) : nil
    }
}
