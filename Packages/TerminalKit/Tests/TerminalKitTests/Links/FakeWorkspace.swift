import Foundation
@testable import TerminalKit

/// A `TerminalWorkspace` that records what the production link handler would open or reveal (brief T12 B test 2);
/// it never calls `NSWorkspace`.
@MainActor
final class FakeWorkspace: TerminalWorkspace {
    private(set) var opened: [URL] = []
    private(set) var revealed: [[URL]] = []
    /// The folders asked to be shown in a Finder window; `showsFolders` is the answer.
    private(set) var shownFolders: [String] = []
    var showsFolders = true

    func open(_ url: URL) -> Bool {
        opened.append(url)
        return true
    }

    func activateFileViewerSelecting(_ fileURLs: [URL]) {
        revealed.append(fileURLs)
    }

    func selectFile(_ fullPath: String?, inFileViewerRootedAtPath rootFullPath: String) -> Bool {
        shownFolders.append(rootFullPath)
        return showsFolders
    }
}
