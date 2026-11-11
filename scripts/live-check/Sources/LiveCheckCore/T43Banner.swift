import Foundation

/// The watcher banner of 43.7 (`WatchFailure.bannerText`): the folder's path as people read it ("~/…/Kite", no
/// trailing slash) inside “ ”, glued with WORD JOINERs (U+2060) so the layout never breaks inside it. Pure.
public enum T43Banner {
    public static let wordJoiner = "\u{2060}"

    public static func unglued(_ text: String) -> String {
        text.replacingOccurrences(of: wordJoiner, with: "")
    }

    /// The app's glue: a joiner before, after and between each two characters.
    public static func glued(_ text: String) -> String {
        text.isEmpty ? text : wordJoiner + text.map(String.init).joined(separator: wordJoiner) + wordJoiner
    }

    /// `folder`'s path with the home folder as `~` and no trailing slash.
    public static func displayPath(_ folder: URL, home: URL) -> String {
        let path = folder.standardizedFileURL.path
        let homePath = home.standardizedFileURL.path
        let trimmed = path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
        if trimmed == homePath {
            return "~"
        }
        return trimmed.hasPrefix(homePath + "/") ? "~" + trimmed.dropFirst(homePath.count) : trimmed
    }

    /// What is wrong with the banner's Accessibility text `text` for the expected path (empty: nothing).
    public static func issues(_ text: String, expectedPath: String) -> [String] {
        var issues: [String] = []
        let plain = unglued(text)
        let expected = T43Labels.watchFailed(path: expectedPath)
        if plain != expected {
            issues.append("text \"\(plain)\" is not \"\(expected)\"")
        }
        if plain.contains("/”") {
            issues.append("the path ends with a slash")
        }
        if !expectedPath.hasPrefix("~/") {
            issues.append("the fixture path \(expectedPath) is not under the home folder")
        }
        if text != plain, !text.contains(glued(expectedPath)) {
            issues.append("word joiners are present but do not glue the whole path")
        }
        return issues
    }

    /// Whether the text carries the glue (else the AX text was stripped of it, and wrapping is judged on screen only).
    public static func isGlued(_ text: String, path: String) -> Bool {
        text.contains(glued(path))
    }
}
