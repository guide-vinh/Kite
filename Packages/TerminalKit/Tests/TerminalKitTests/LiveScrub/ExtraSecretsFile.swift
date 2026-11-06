import Foundation

/// The optional local list of extra secrets, `recordings/claude/extra-secrets.txt` (brief T16 B1): one secret per
/// line; surrounding spaces, tabs and carriage returns are trimmed; empty lines and lines starting with `#` are
/// skipped. The file stays in the ignored recordings folder.
enum ExtraSecretsFile {
    static let fileName = "extra-secrets.txt"
    private static let commentPrefix = "#"

    static func secrets(fromText text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let secret = line.trimmingCharacters(in: .whitespaces)
            return secret.isEmpty || secret.hasPrefix(commentPrefix) ? nil : secret
        }
    }
}
