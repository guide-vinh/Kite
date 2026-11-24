import Foundation

/// A model id's short name for a menu bar row (step 52): "claude-opus-5-5" → "Opus 5.5", "claude-haiku-4-5-20251001" →
/// "Haiku 4.5", "claude-3-5-sonnet-20241022" → "Sonnet 3.5"; Codex's OpenAI ids (G3-B): "gpt-5-codex" → "GPT-5 Codex",
/// "gpt-5.1-codex-mini" → "GPT-5.1 Codex Mini", "gpt-4o-2024-08-06" → "GPT-4o" (snapshot dates left out). Any other id
/// is shown as it is, cut to `Limits.menuBarModelNameLength` characters with an ellipsis. Model families are product
/// names, not translated.
enum MenuBarModelName {
    /// The Claude families the short form knows, by their id component.
    static let claudeFamilies = ["opus": "Opus", "sonnet": "Sonnet", "haiku": "Haiku"]
    private static let claudePrefix = "claude"
    private static let gptPrefix = "gpt"
    private static let gptName = "GPT"
    private static let separator: Character = "-"
    /// A version component is one or two digits; longer runs of digits are a snapshot date.
    private static let maxVersionDigits = 2
    private static let ellipsis = "…"

    static func short(_ id: String) -> String {
        let base = id.split(separator: "[", maxSplits: 1).first.map(String.init) ?? id
        return claude(base) ?? gpt(base) ?? cut(id)
    }

    /// "gpt-5-codex" → "GPT-5 Codex": the version joined to "GPT-", then the other words capitalized; parts made only
    /// of digits after the version (a snapshot date) are left out.
    private static func gpt(_ id: String) -> String? {
        let parts = id.lowercased().split(separator: separator).map(String.init)
        guard parts.count >= 2, parts[0] == gptPrefix, let first = parts[1].first, first.isASCIIDigit else {
            return nil
        }
        let words = parts.dropFirst(2).filter { !$0.allSatisfy(\.isASCIIDigit) }.map(\.capitalized)
        return (["\(gptName)\(separator)\(parts[1])"] + words).joined(separator: " ")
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
