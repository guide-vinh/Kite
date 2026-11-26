import Foundation

/// Check X's reading of a saved file: Settings > Editor "Trim trailing whitespace" removes the spaces at line ends
/// except in Markdown (two spaces there are a line break), "Ensure final newline" ends every file with one newline.
public enum EditorSaveCleanup {
    /// Line `index` of `saved` ends without spaces or tabs.
    public static func lineIsTrimmed(_ saved: String, line index: Int) -> Bool {
        let all = EditorTextLines.lines(saved)
        guard index >= 0, index < all.count else { return false }
        return all[index] == all[index].replacingOccurrences(of: "[ \\t]+$", with: "", options: .regularExpression)
    }

    /// Line `index` of `saved` still ends with `spaces` spaces.
    public static func lineKeepsSpaces(_ saved: String, line index: Int, spaces: Int) -> Bool {
        let all = EditorTextLines.lines(saved)
        guard index >= 0, index < all.count, spaces > 0 else { return false }
        return all[index].hasSuffix(String(repeating: " ", count: spaces))
    }

    /// The file ends with a newline.
    public static func endsWithNewline(_ saved: String) -> Bool {
        saved.hasSuffix("\n")
    }

    /// Everything but the edited line is as before: `saved` without its final newline equals `expectedBody`.
    public static func bodyMatches(_ saved: String, expectedBody: String) -> Bool {
        (saved.hasSuffix("\n") ? String(saved.dropLast()) : saved) == expectedBody
    }
}
