import Foundation
@testable import Kite
import Testing

/// REOPENTAB: the project's closed tabs, newest first out, capped at `Limits.maxClosedTabs`.
@MainActor
struct ClosedTabHistoryTests {
    private static func entry(_ name: String) -> ClosedTab {
        .editor(ClosedEditorTab(
            url: URL(filePath: "/p/\(name)"), place: EditorStripPlace(pane: .primary, slot: 0), viewState: nil,
            wrapsLines: nil, showsMarkdownPreview: false
        ))
    }

    private static func name(_ entry: ClosedTab?) -> String? {
        guard case let .editor(closed) = entry else {
            return nil
        }
        return closed.url.lastPathComponent
    }

    @Test func emptyCannotReopen() {
        let history = ClosedTabHistory()
        #expect(!history.canReopen)
        #expect(Self.name(history.pop()) == nil)
    }

    @Test func newestComesBackFirstThenFurtherBack() {
        let history = ClosedTabHistory()
        history.push(Self.entry("a"))
        history.push(Self.entry("b"))
        #expect(history.canReopen)
        #expect(Self.name(history.pop()) == "b")
        #expect(Self.name(history.pop()) == "a")
        #expect(!history.canReopen)
    }

    @Test func theOldestGoesBeyondTheLimit() {
        let history = ClosedTabHistory()
        for index in 0 ..< Limits.maxClosedTabs + 3 {
            history.push(Self.entry("\(index)"))
        }
        #expect(history.entries.count == Limits.maxClosedTabs)
        #expect(Self.name(history.entries.first) == "3")
        #expect(Self.name(history.pop()) == "\(Limits.maxClosedTabs + 2)")
    }

    @Test func theLimitIsTwenty() {
        #expect(Limits.maxClosedTabs == 20)
    }
}
