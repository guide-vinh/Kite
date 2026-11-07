import AppKit
import CoreKit
@testable import Kite
import Testing

/// The sign that a failure's output goes on (brief 29B r3 fix 1, F5): the rule, then the real card in the real window.
@MainActor
@Suite(.serialized)
struct CommitOutputFadeTests {
    private static let long = (1 ... 40).map { "hook line \($0)" }.joined(separator: "\n")
    private static let short = "one line\n"

    @Test func noFadeWhenEverythingFits() {
        let fade = CommitOutputFade(viewport: 100, boxTop: 0, boxBottom: 100)
        #expect(fade.height(limit: 28, slack: 1) == 0)
    }

    @Test func aFadeWhileMoreSitsBelow() {
        let fade = CommitOutputFade(viewport: 100, boxTop: 0, boxBottom: 300)
        #expect(fade.height(limit: 28, slack: 1) == 28)
    }

    @Test func noFadeAtTheEnd() {
        #expect(CommitOutputFade(viewport: 100, boxTop: -200, boxBottom: 100.5).height(limit: 28, slack: 1) == 0)
        #expect(CommitOutputFade(viewport: 100, boxTop: -200, boxBottom: 102).height(limit: 28, slack: 1) == 28)
    }

    @Test func theFadeStaysInsideTheBox() {
        #expect(CommitOutputFade(viewport: 100, boxTop: 90, boxBottom: 300).height(limit: 28, slack: 1) == 10)
        #expect(CommitOutputFade(viewport: 100, boxTop: 120, boxBottom: 300).height(limit: 28, slack: 1) == 0)
    }

    private func failed(output: String, probe: CommitOutputFadeProbe) async throws -> BranchSnapshotWindow {
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        options.fadeProbe = probe
        let hosted = try #require(await BranchSnapshotWindow(options))
        let commit = hosted.workspace.commit
        #expect(await Poll.until { commit.isAvailable })
        await hosted.project.fixture.commit.setFailure(.commitFailed(output: output))
        commit.draft = "Subject"
        commit.commit()
        await commit.waitUntilIdle()
        #expect(commit.failure != nil)
        return hosted
    }

    /// The card's scroller once the commit area's layout has settled. The fade can report a height in the first layout
    /// pass, before the area and its key catcher (the area's background) take the card's final height, so a single
    /// look may land on an in-between frame. This waits, bounded (`Poll.defaultTimeout`), until the scroller lies
    /// inside the area, then requires it exactly as before.
    private func settledScroller(in window: NSWindow) async throws -> NSScrollView {
        _ = await Poll.until { // Its result is not checked here: `scroller(in:)` below requires the same view.
            window.layoutIfNeeded()
            return lookUpScroller(in: window) != nil
        }
        return try scroller(in: window)
    }

    /// The same lookup as `scroller(in:)`, without recording an issue while the layout settles.
    private func lookUpScroller(in window: NSWindow) -> NSScrollView? {
        guard let root = window.contentView, let field = Self.views(of: CommitTextView.self, in: root).first,
              let catcher = Self.views(of: ShortcutKeyCatcher.CatcherView.self, in: root).first(where: {
                  $0.convert($0.bounds, to: nil).contains(field.convert(field.bounds, to: nil))
              })
        else {
            return nil
        }
        let frame = catcher.convert(catcher.bounds, to: nil)
        return Self.views(of: NSScrollView.self, in: root).first {
            frame.contains($0.convert($0.bounds, to: nil)) && !($0.documentView is NSTextView)
        }
    }

    /// The card's scroller: the one that holds neither the message nor the list.
    private func scroller(in window: NSWindow) throws -> NSScrollView {
        let root = try #require(window.contentView)
        let field = try #require(Self.views(of: CommitTextView.self, in: root).first)
        let catcher = try #require(Self.views(of: ShortcutKeyCatcher.CatcherView.self, in: root).first {
            $0.convert($0.bounds, to: nil).contains(field.convert(field.bounds, to: nil))
        })
        let frame = catcher.convert(catcher.bounds, to: nil)
        return try #require(Self.views(of: NSScrollView.self, in: root).first {
            frame.contains($0.convert($0.bounds, to: nil)) && !($0.documentView is NSTextView)
        })
    }

    private static func views<T: NSView>(of _: T.Type, in root: NSView) -> [T] {
        ((root as? T).map { [$0] } ?? []) + root.subviews.flatMap { views(of: T.self, in: $0) }
    }

    private func scroll(_ scroller: NSScrollView, toEnd: Bool) throws {
        let document = try #require(scroller.documentView)
        let end = document.frame.height - scroller.contentView.bounds.height
        let wantsLastPixel = toEnd == document.isFlipped
        scroller.contentView.scroll(to: NSPoint(x: 0, y: wantsLastPixel ? end : 0))
        scroller.reflectScrolledClipView(scroller.contentView)
    }

    @Test func aLongOutputFadesUntilItsEnd() async throws {
        let probe = CommitOutputFadeProbe()
        let hosted = try await failed(output: Self.long, probe: probe)
        #expect(await Poll.until { probe.height > 0 }, "more sits below")
        let scroller = try await settledScroller(in: hosted.window)
        try scroll(scroller, toEnd: true)
        #expect(await Poll.until { probe.height == 0 }, "scrolled to the end")
        try scroll(scroller, toEnd: false)
        #expect(await Poll.until { probe.height > 0 }, "back at the top")
        await hosted.close()
    }

    @Test func aShortOutputHasNoFade() async throws {
        let probe = CommitOutputFadeProbe()
        let hosted = try await failed(output: Self.short, probe: probe)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(probe.height == 0)
        await hosted.close()
    }

    @Test func theTextUnderTheFadeIsTheOutputItself() async throws {
        let probe = CommitOutputFadeProbe()
        let hosted = try await failed(output: Self.long, probe: probe)
        #expect(hosted.workspace.commit.failure?.displayedOutput == Self.long)
        await hosted.close()
    }
}
