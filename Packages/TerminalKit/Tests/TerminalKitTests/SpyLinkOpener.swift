import Foundation
@testable import TerminalKit

/// Records links instead of opening them with `NSWorkspace`.
@MainActor
final class SpyLinkOpener: TerminalLinkOpening {
    private(set) var opened: [URL] = []

    func open(_ url: URL) {
        opened.append(url)
    }
}
