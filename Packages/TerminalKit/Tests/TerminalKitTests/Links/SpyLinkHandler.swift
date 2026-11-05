import Foundation
@testable import TerminalKit

/// A `TerminalLinkHandling` that only records its calls (brief T12 B test 2): nothing is ever opened.
@MainActor
final class SpyLinkHandler: TerminalLinkHandling {
    enum Call: Equatable {
        case openWeb(URL)
        case openInEditor(URL)
        case revealInFinder(URL)
    }

    private(set) var calls: [Call] = []

    func openWeb(_ url: URL) {
        calls.append(.openWeb(url))
    }

    func openInEditor(_ fileURL: URL) {
        calls.append(.openInEditor(fileURL))
    }

    func revealInFinder(_ fileURL: URL) {
        calls.append(.revealInFinder(fileURL))
    }
}
