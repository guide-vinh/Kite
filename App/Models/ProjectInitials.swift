import Foundation

/// The two-character initials on a project's rail avatar (project rail spec §1): the first letter of each of the first
/// two words ("maple-web" → "GW", "SwiftTerm" → "ST"), or the first two letters of a single word with the first one
/// uppercased ("Kite" → "Ki", "dotfiles" → "Do"). Words are split on `-`, `_`, spaces and camelCase humps. Works on
/// grapheme clusters, so emoji and combining marks are never cut in half.
enum ProjectInitials {
    /// The characters that separate words in a folder name.
    private static let separators: Set<Character> = ["-", "_", " "]
    /// How many characters the initials have at most.
    private static let length = 2

    static func make(from name: String) -> String {
        let words = words(in: name)
        if words.count >= length {
            return words.prefix(length).map { uppercasedFirst(of: $0, count: 1) }.joined()
        }
        guard let word = words.first else {
            return ""
        }
        return uppercasedFirst(of: word, count: length)
    }

    /// The first `count` characters of `word`, the first one uppercased.
    private static func uppercasedFirst(of word: String, count: Int) -> String {
        guard let first = word.first else {
            return ""
        }
        return String(first).uppercased() + String(word.dropFirst().prefix(count - 1))
    }

    /// The words of `name`: separated by `separators`, and a new word at each lowercase-to-uppercase step.
    static func words(in name: String) -> [String] {
        var words: [String] = []
        var current = ""
        var previous: Character?
        for character in name {
            if separators.contains(character) {
                words.append(current)
                current = ""
                previous = nil
                continue
            }
            if let previous, previous.isLowercase, character.isUppercase {
                words.append(current)
                current = ""
            }
            current.append(character)
            previous = character
        }
        words.append(current)
        return words.filter { !$0.isEmpty }
    }
}
