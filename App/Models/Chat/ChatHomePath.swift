import Foundation

/// A path as the Chat view shows it (CHATVIEW): standardized, with the given home folder as `~` (Lead note d: the home
/// is passed in, so a render's invented home shows as `~` too, and tests never depend on the machine's home). Pure.
enum ChatHomePath {
    static func abbreviate(_ path: String, home: URL) -> String {
        let path = (path as NSString).standardizingPath
        let homePath = (home.path(percentEncoded: false) as NSString).standardizingPath
        guard !homePath.isEmpty, homePath != "/" else {
            return path
        }
        if path == homePath {
            return "~"
        }
        let prefix = homePath + "/"
        return path.hasPrefix(prefix) ? "~/" + path.dropFirst(prefix.count) : path
    }

    static func abbreviate(_ url: URL, home: URL) -> String {
        abbreviate(url.path(percentEncoded: false), home: home)
    }
}
