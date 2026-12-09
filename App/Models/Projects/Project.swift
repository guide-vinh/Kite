import Foundation

/// An opened project: a validated, canonical folder URL.
struct Project: Sendable, Equatable {
    let url: URL

    /// The folder's name, shown as the window title and the main area headline.
    var name: String {
        url.lastPathComponent
    }

    /// The folder's full path with the home directory abbreviated to `~`.
    var displayPath: String {
        displayPath(home: FileManager.default.homeDirectoryForCurrentUser)
    }

    /// The folder's full path with `home` abbreviated to `~`.
    func displayPath(home: URL) -> String {
        var path = url.path(percentEncoded: false)
        if path.count > 1, path.hasSuffix("/") {
            path.removeLast() // A folder URL ends with "/"; show the path as Finder does.
        }
        return HomeAbbreviatedPath.text(for: path, home: home.path(percentEncoded: false))
    }
}
