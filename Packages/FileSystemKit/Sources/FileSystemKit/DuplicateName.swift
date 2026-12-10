import Foundation

/// The names Duplicate tries, as Finder counts them: `notes.txt` → `notes copy.txt`, `notes copy 2.txt`, … with the
/// caller's localized `word`. A folder's name and a dotfile's are not split at the dot (`v1.2` → `v1.2 copy`).
enum DuplicateName {
    static func candidate(_ name: String, word: String, number: Int, isFolder: Bool) -> String {
        let suffix = number < KeepBothName.firstNumber ? " \(word)" : " \(word) \(number)"
        guard !isFolder, let dot = name.lastIndex(of: "."), dot != name.startIndex else {
            return name + suffix
        }
        return "\(name[..<dot])\(suffix)\(name[dot...])"
    }
}
