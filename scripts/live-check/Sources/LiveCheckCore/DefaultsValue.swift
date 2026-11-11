import Foundation

/// A typed value for `defaults write <copy domain> <key> -bool|-int|-string|-data <value>`. `json:` text is stored as
/// `-data` (its UTF-8 bytes in hex): Kite keeps every setting as JSON-encoded `Data`.
public enum DefaultsValue: Sendable, Equatable {
    case bool(Bool)
    case int(Int)
    case string(String)
    case data(Data)

    /// The type flag and the value, as `defaults write` takes them.
    public var arguments: [String] {
        switch self {
        case let .bool(value): ["-bool", value ? "true" : "false"]
        case let .int(value): ["-int", String(value)]
        case let .string(value): ["-string", value]
        case let .data(value): ["-data", value.map { String(format: "%02x", $0) }.joined()]
        }
    }

    /// `bool:` accepts true/false/yes/no/1/0; `int:` a whole number; `string:` anything; `json:` valid JSON (stored
    /// as data). Without a prefix: `true`/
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
        if let rest = text.dropPrefix("json:") {
            let bytes = Data(rest.utf8)
            // try?: only validity matters; the parser's error text adds nothing to the usage error.
            guard (try? JSONSerialization.jsonObject(with: bytes, options: .fragmentsAllowed)) != nil else {
                throw UsageError.badDefault("\(text) is not valid JSON")
            }
            return .data(bytes)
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
