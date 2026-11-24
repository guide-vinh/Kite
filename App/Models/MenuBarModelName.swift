import Foundation

/// A model id's short name for a menu bar row (step 52): "claude-opus-5-5" → "Opus 5.5", "claude-haiku-4-5-20251001" →
/// "Haiku 4.5", "claude-3-5-sonnet-20241022" → "Sonnet 3.5". Any other id is shown as it is, cut to
/// `Limits.menuBarModelNameLength` characters with an ellipsis. Model families are product names, not translated.
enum MenuBarModelName {
    /// The Claude families the short form knows, by their id component.
    static let claudeFamilies = ["opus": "Opus", "sonnet": "Sonnet", "haiku": "Haiku"]
    private static let claudePrefix = "claude"
    private static let separator: Character = "-"
    /// A version component is one or two digits; longer runs of digits are a snapshot date.
    private static let maxVersionDigits = 2
    private static let ellipsis = "…"

    static func short(_ id: String) -> String {
        let base = id.split(separator: "[", maxSplits: 1).first.map(String.init) ?? id
        return claude(base) ?? cut(id)
    }

    private static func claude(_ id: String) -> String? {
        let parts = id.lowercased().split(separator: separator).map(String.init)
        guard parts.first == claudePrefix else {
            return nil
        }
        var family: String?
        var version: [String] = []
        for part in parts.dropFirst() {
            if let name = claudeFamilies[part], family == nil {
                family = name
            } else if isVersion(part) {
                version.append(part)
            } else {
                break
            }
        }
        guard let family, !version.isEmpty else {
            return nil
        }
        return "\(family) \(version.joined(separator: "."))"
    }

    private static func isVersion(_ part: String) -> Bool {
        !part.isEmpty && part.count <= maxVersionDigits && part.allSatisfy(\.isASCIIDigit)
    }

    private static func cut(_ id: String) -> String {
        guard id.count > Limits.menuBarModelNameLength else {
            return id
        }
        return String(id.prefix(Limits.menuBarModelNameLength - 1)) + ellipsis
    }
}

private extension Character {
    var isASCIIDigit: Bool {
        isASCII && isNumber
    }
}
