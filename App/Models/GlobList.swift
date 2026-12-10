import Foundation

/// The include / exclude fields of Find in Files: comma-separated `fnmatch(3)` patterns ("*.swift, docs/*"). Pure.
enum GlobList {
    private static let separator: Character = ","

    /// The patterns in `text`, trimmed, empty ones dropped.
    static func patterns(in text: String) -> [String] {
        text.split(separator: separator)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}
