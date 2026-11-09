import AppKit
import CoreKit
@testable import Kite
import Testing

/// The commit area and the amend card stay inside the real window at its minimum size, at both ends of the text sizes,
/// with the longest failure and a long message.
@MainActor
@Suite(.serialized)
struct CommitMinimumWindowTests {
    private static let output = (1 ... 60).map { "error: line \($0) of what the hook said, long enough to wrap" }
        .joined(separator: "\n")
    private static let longSubject = String(repeating: "A very long subject that says everything. ", count: 30)

    private func window(_ size: UITextSize, sidebarWidth: Double?, probe: PopupCardFrameProbe) async throws
        -> BranchSnapshotWindow
    {
        var options = BranchSnapshotWindow.Options(size: size)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.long)
        options.sidebarWidth = sidebarWidth
        options.cardProbe = probe
        options.contentSize = NSSize(
            width: size.scale.length(Layout.windowMinWidth), height: size.scale.length(Layout.windowMinHeight)
        )
        let hosted = try #require(await BranchSnapshotWindow(options))
        #expect(await Poll.until { hosted.workspace.commit.isAvailable })
        return hosted
    }

    private func settle(_ hosted: BranchSnapshotWindow) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        hosted.window.layoutIfNeeded()
    }

    /// The commit area's frame in the window: its key catcher fills it, and the field is inside.
    private func areaFrame(in window: NSWindow) throws -> CGRect {
        let root = try #require(window.contentView)
        let field = try #require(Self.views(of: CommitTextView.self, in: root).first?.enclosingScrollView)
        let fieldFrame = field.convert(field.bounds, to: nil)
        let catchers = Self.views(of: ShortcutKeyCatcher.CatcherView.self, in: root)
        let frames = catchers.map { $0.convert($0.bounds, to: nil) }
        return try #require(frames.first { $0.contains(fieldFrame) })
    }

    private static func views<T: NSView>(of _: T.Type, in root: NSView) -> [T] {
        (root as? T).map { [$0] } ?? [] + root.subviews.flatMap { views(of: T.self, in: $0) }
    }

    /// The toast is the only success surface: the area under the list keeps its height through a commit, with and
    /// without the line that says why Amend is disabled.
    @Test(arguments: [GitChangesSample.all, GitChangesSample.pushed])
    func aSuccessDoesNotMoveTheCommitArea(status: GitRepositoryStatus) async throws {
        var options = BranchSnapshotWindow.Options(size: .medium)
        options.sidebarTab = .changes
        options.status = .success(status)
        let hosted = try #require(await BranchSnapshotWindow(options))
        let commit = hosted.workspace.commit
        #expect(await Poll.until { commit.isAvailable })
        try await settle(hosted)
        let before = try areaFrame(in: hosted.window)
        commit.draft = "feat(git): branch popup"
        commit.commit()
        #expect(await Poll.until { commit.success != nil })
        try await settle(hosted)
        #expect(commit.success != nil, "still on screen when measured")
        let after = try areaFrame(in: hosted.window)
        #expect(after.height == before.height, "\(before) then \(after)")
        #expect(after.minY == before.minY)
        await hosted.close()
    }

    @Test(arguments: [UITextSize.medium, .extraLarge], [nil, Layout.sidebarMinWidth] as [Double?])
    func theLongestFailureStaysInside(size: UITextSize, sidebarWidth: Double?) async throws {
        let hosted = try await window(size, sidebarWidth: sidebarWidth, probe: PopupCardFrameProbe())
        let commit = hosted.workspace.commit
        await hosted.project.fixture.commit.setFailure(.commitFailed(output: Self.output))
        await hosted.project.fixture.commit.setIdentity(.success(false))
        await hosted.project.fixture.commit.setLast(.success(FakeGitCommitService.last))
        commit.toggleAmend()
        await commit.waitUntilIdle()
        commit.confirmAmend()
        commit.draft = (1 ... 30).map { "line \($0)" }.joined(separator: "\n")
        commit.commit()
        await commit.waitUntilIdle()
        #expect(commit.failure != nil)
        try await settle(hosted)
        let area = try areaFrame(in: hosted.window)
        let bounds = try #require(hosted.window.contentView?.bounds)
        #expect(area.minY >= bounds.minY, "\(area) in \(bounds)")
        #expect(area.maxY <= bounds.maxY, "\(area) in \(bounds)")
        await hosted.close()
    }

    @Test(arguments: [UITextSize.medium, .extraLarge])
    func aLongAmendCardKeepsItsButtons(size: UITextSize) async throws {
        let probe = PopupCardFrameProbe()
        let hosted = try await window(size, sidebarWidth: nil, probe: probe)
        let commit = hosted.workspace.commit
        let summary = GitCommitSummary(
            oid: "a", shortOID: "a1b2c3d", subject: Self.longSubject, message: Self.longSubject
        )
        await hosted.project.fixture.commit.setLast(.success(summary))
        commit.toggleAmend()
        await commit.waitUntilIdle()
        #expect(commit.amendCard != nil)
        try await settle(hosted)
        let card = try #require(probe.frame)
        let bounds = try #require(hosted.window.contentView?.bounds)
        #expect(card.maxY + Layout.findPopupVerticalWindowMargin <= bounds.maxY + 1, "\(card) in \(bounds)")
        #expect(card.maxX <= bounds.maxX, "\(card) in \(bounds)")
        commit.cancelAmend()
        await hosted.close()
    }
}
