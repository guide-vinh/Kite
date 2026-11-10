import AppKit
import CoreKit
@testable import Kite
import Testing

/// The commit message's first line stays whole at the top of the field under legacy scroll bars (step 41b): a narrow
/// sidebar, Extra Large text and a message that wraps once the scroller takes its gutter. The legacy style is forced
/// on the editor's own scroll view here, never through a preference, so the test reads the same on every machine.
@MainActor
struct CommitMessageFirstLineTests {
    /// Layout passes run after the message lands; the first line is checked after each.
    private static let layoutPasses = 8

    private func editorScrollView(in window: NSWindow) -> NSScrollView? {
        guard let content = window.contentView else { return nil }
        return DiffHostedWindow.descendants(of: content)
            .compactMap { $0 as? NSScrollView }
            .first { $0.documentView is CommitTextView }
    }

    /// The first line's top, in the text view, is at or below the top of what the clip view shows.
    private func firstLineIsWhole(in scrollView: NSScrollView) -> Bool {
        guard let textView = scrollView.documentView as? NSTextView, let manager = textView.layoutManager,
              manager.numberOfGlyphs > 0
        else {
            return false
        }
        let fragment = manager.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil)
        let top = fragment.minY + textView.textContainerOrigin.y
        return top >= textView.visibleRect.minY
    }

    @Test func firstLineIsWholeWithLegacyScrollers() async throws {
        var options = BranchSnapshotWindow.Options(size: .extraLarge)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        options.sidebarWidth = Layout.sidebarMinWidth
        let window = try #require(await BranchSnapshotWindow(options))
        let commit = window.workspace.commit
        #expect(await Poll.until { commit.isAvailable })
        #expect(await Poll.until { editorScrollView(in: window.window) != nil })
        let scrollView = try #require(editorScrollView(in: window.window))
        scrollView.scrollerStyle = .legacy
        commit.toggleAmend()
        #expect(await Poll.until { commit.amendCard != nil })
        commit.confirmAmend()
        #expect(await Poll.until { (scrollView.documentView as? NSTextView)?.string == commit.draft })
        #expect(!commit.draft.isEmpty)
        for pass in 0 ..< Self.layoutPasses {
            window.window.layoutIfNeeded()
            window.window.displayIfNeeded()
            await Task.yield()
            #expect(firstLineIsWhole(in: scrollView), "first line cut at the top after layout pass \(pass)")
        }
        #expect(await Poll.until(timeout: .milliseconds(300)) { !firstLineIsWhole(in: scrollView) } == false)
        await window.project.fixture.commit.release()
        await commit.waitUntilIdle()
        await window.close()
    }
}
