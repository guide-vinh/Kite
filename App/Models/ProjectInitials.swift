import Foundation

/// The two-character initials on a project's rail avatar (project rail spec §1): the first letter of each of the first
/// two words ("maple-web" → "MW", "TinyRadio" → "TR"), or the first two letters of a single word ("Kite" → "KI",
/// "dotfiles" → "DO"), always uppercased so the tiles read alike (UX2-17: "Ki" beside "MW" looked mixed). Words are
/// split on `-`, `_`, spaces and camelCase humps. Works on grapheme clusters, so emoji and combining marks are never
/// cut in half.
enum ProjectInitials {
    /// The characters that separate words in a folder name.
    private static let separators: Set<Character> = ["-", "_", " "]
    /// How many characters the initials have at most.
    private static let length = 2

    static func make(from name: String) -> String {
        let words = words(in: name)
        if words.count >= length {
            return words.prefix(length).map { uppercasedPrefix(of: $0, count: 1) }.joined()
        }
        guard let word = words.first else {
            return ""
        }
        return uppercasedPrefix(of: word, count: length)
    }

    /// The first `count` characters of `word`, uppercased (each grapheme on its own, so none is cut or grows).
    private static func uppercasedPrefix(of word: String, count: Int) -> String {
        word.prefix(count).map { String($0).uppercased() }.joined()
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
