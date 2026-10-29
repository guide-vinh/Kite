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
        (url.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
    }
}
