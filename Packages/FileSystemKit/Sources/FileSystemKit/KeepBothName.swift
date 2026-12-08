import Foundation

/// The names Keep Both tries, as Finder counts them: `notes.txt` → `notes 2.txt`, `notes 3.txt`, … A folder's name and
/// a dotfile's are not split at the dot (`v1.2` → `v1.2 2`, `.env` → `.env 2`).
enum KeepBothName {
    static let firstNumber = 2

    static func candidate(_ name: String, number: Int, isFolder: Bool) -> String {
        guard !isFolder, let dot = name.lastIndex(of: "."), dot != name.startIndex else {
            return "\(name) \(number)"
        }
        return "\(name[..<dot]) \(number)\(name[dot...])"
    }
}
