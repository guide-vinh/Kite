import Foundation

/// The words a hub file uses for "nothing" in a cell or a `key: value` line (HUBV2): empty, a dash, "none", "n/a",
/// "không" (a trailing full stop ignored). Pure.
enum HubNoneValue {
    private static let words: Set<String> = ["", "-", "--", "—", "–", "none", "n/a", "no", "không", "không có", "chưa"]
    private static let trailing = CharacterSet(charactersIn: ".").union(.whitespaces)

    /// `text` trimmed, or `nil` when it says "nothing".
    static func value(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let word = trimmed.trimmingCharacters(in: trailing).lowercased()
        return words.contains(word) ? nil : trimmed
    }
}
