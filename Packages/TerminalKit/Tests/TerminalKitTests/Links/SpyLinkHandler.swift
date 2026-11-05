import Foundation
@testable import TerminalKit

/// A `TerminalLinkHandling` that only records its calls (brief T12 B test 2): nothing is ever opened.
@MainActor
final class SpyLinkHandler: TerminalLinkHandling {
    enum Call: Equatable {
        case openWeb(URL)
        case openInEditor(URL, TerminalFileLine?)
        case revealInFinder(URL)
    }

    private(set) var calls: [Call] = []

    func openWeb(_ url: URL) {
        calls.append(.openWeb(url))
    }

    func openInEditor(_ fileURL: URL, line: TerminalFileLine?) {
        calls.append(.openInEditor(fileURL, line))
    }

    func revealInFinder(_ fileURL: URL) {
        calls.append(.revealInFinder(fileURL))
    }
}
