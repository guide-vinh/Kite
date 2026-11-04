import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// `setTerminalTitle` on the proxy: both `onTitleChange` and the forwarding target get the sanitized title; a title
/// that sanitizes to nothing reaches neither.
@MainActor
struct TerminalDelegateProxyTitleTests {
    private func makeProxy(target: SpyTerminalDelegate, titles: @escaping (String) -> Void) -> TerminalDelegateProxy {
        let proxy = TerminalDelegateProxy(
            target: target,
            linkOpener: SpyLinkOpener(),
            logger: TerminalTestSupport.logger,
            currentEvent: { nil }
        )
        proxy.onTitleChange = titles
        return proxy
    }

    @Test func sanitizedTitleReachesObserverAndTarget() {
        let target = SpyTerminalDelegate()
        var observed: [String] = []
        let proxy = makeProxy(target: target) { observed.append($0) }
        proxy.setTerminalTitle(source: TerminalView(frame: .zero), title: "a\u{1B}b\u{202E}c\u{07}")
        #expect(observed == ["abc"])
        #expect(target.titles == ["abc"])
    }

    @Test func emptySanitizedTitleReachesNeither() {
        let target = SpyTerminalDelegate()
        var observed: [String] = []
        let proxy = makeProxy(target: target) { observed.append($0) }
        proxy.setTerminalTitle(source: TerminalView(frame: .zero), title: "\u{1B}\u{07}\u{202E}")
        proxy.setTerminalTitle(source: TerminalView(frame: .zero), title: "")
        #expect(observed.isEmpty)
        #expect(target.titles.isEmpty)
    }
}
