import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Real clicks in the commit area (brief 29B r3 fix 1, F7): the toggle, the amend card's buttons on a real temp
/// repository with an isolated config, and the failure card's × and "Edit message".
@MainActor
@Suite(.serialized)
struct CommitClickTests {
    private typealias Factory = GitStatusFactory

    private let loggerFactory = LoggerFactory(subsystem: "kite.tests")
    private static let status = Factory.status(
        aheadBehind: GitAheadBehind(ahead: 2, behind: 0),
        changes: [Factory.change("s.txt", index: .modified)],
        root: SnapshotProject.root
    )

    /// Sends one real click at `control`'s centre through `NSWindow.sendEvent`.
    private func click(_ control: CommitControlProbe.Control, in window: NSWindow, probe: CommitControlProbe) throws {
        let frame = try #require(probe.frames[control], "\(control) is not on screen")
        let height = try #require(window.contentView?.bounds.height)
        let point = NSPoint(x: frame.midX, y: height - frame.midY)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            try window.sendEvent(#require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            )))
        }
    }

    // MARK: A real repository

    @MainActor
    private struct RealWindow {
        let repository: TemporaryGitRepository
        let live: LiveWorkspace
        let window: NSWindow
        let probe: CommitControlProbe

        var commit: CommitViewModel {
            live.workspace.commit
        }

        func state() async throws -> [String] {
            try await [
                repository.output(["rev-parse", "HEAD"]),
                repository.output(["log", "--format=%H %s"]),
                repository.output(["status", "--porcelain"]),
            ]
        }
    }

    private func real() async throws -> RealWindow {
        let repository = try await TemporaryGitRepository(loggerFactory: loggerFactory)
        try await repository.run(["switch", "--quiet", "--create", "main"])
        try repository.write("a.txt", "one\n")
        try await repository.run(["add", "."])
        try await repository.run(["commit", "--quiet", "-m", "first"])
        try repository.write("b.txt", "staged\n")
        try await repository.run(["add", "."])
        let live = LiveWorkspace(
            repository: repository, loggerFactory: loggerFactory, watcher: FakeFileWatcher(finishesAtOnce: true)
        )
        await live.workspace.start()
        await live.workspace.commit.waitUntilIdle()
        live.workspace.sidebarTab = .changes
        let probe = CommitControlProbe()
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: live.workspace).environment(\.commitControlProbe, probe),
            appearance: .aqua
        )
        window.orderFront(nil)
        #expect(await Poll.until { probe.frames[.amendToggle] != nil })
        return RealWindow(repository: repository, live: live, window: window, probe: probe)
    }

    private func close(_ real: RealWindow) async {
        real.live.workspace.close()
        real.window.close()
        real.repository.remove()
    }

    /// Clicks the toggle and waits for the card's own Cancel.
    private func openCard(_ real: RealWindow) async throws {
        try click(.amendToggle, in: real.window, probe: real.probe)
        #expect(await Poll.until { real.commit.amendCard != nil }, "the click opened the card")
        #expect(await Poll.until { real.probe.frames[.cardCancel] != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The card's opening animation moves its buttons.
    }

    @Test func theToggleOpensTheCardAndCommitsNothing() async throws {
        let real = try await real()
        let before = try await real.state()
        try await openCard(real)
        #expect(!real.commit.isAmending)
        await real.commit.waitUntilIdle()
        #expect(try await real.state() == before)
        real.commit.cancelAmend()
        await close(real)
    }

    @Test func theCardsCancelLeavesHeadAndTheDraft() async throws {
        let real = try await real()
        real.commit.draft = "Mine"
        let before = try await real.state()
        try await openCard(real)
        try click(.cardCancel, in: real.window, probe: real.probe)
        #expect(await Poll.until { real.commit.amendCard == nil }, "the click closed the card")
        await real.commit.waitUntilIdle()
        #expect(!real.commit.isAmending)
        #expect(real.commit.draft == "Mine")
        #expect(try await real.state() == before)
        await close(real)
    }

    /// The card's Amend only confirms: the field takes the last message, and git has not run.
    @Test func theCardsAmendConfirmsAndCommitsNothing() async throws {
        let real = try await real()
        real.commit.draft = "Mine"
        let before = try await real.state()
        try await openCard(real)
        try click(.cardAmend, in: real.window, probe: real.probe)
        #expect(await Poll.until { real.commit.isAmending }, "the click confirmed")
        #expect(real.commit.draft == "first")
        await real.commit.waitUntilIdle()
        #expect(try await real.state() == before)
        await close(real)
    }

    // MARK: The failure card, over fakes

    private func failed(probe: CommitControlProbe) async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, sessions: [], gitStatus: Self.status,
            wrap: { AnyView($0.environment(\.commitControlProbe, probe)) }
        )
        #expect(await Poll.until { harness.workspace.commit.isAvailable })
        harness.workspace.sidebarTab = .changes
        harness.window.orderFront(nil)
        await harness.project.fixture.commit.setFailure(.commitFailed(output: "rejected\n"))
        harness.workspace.commit.draft = "Subject"
        harness.workspace.commit.commit()
        await harness.workspace.commit.waitUntilIdle()
        #expect(await Poll.until { probe.frames[.failureEdit] != nil })
        return harness
    }

    @Test func theCrossClosesTheCardAndKeepsTheMessage() async throws {
        let probe = CommitControlProbe()
        let harness = try await failed(probe: probe)
        try click(.failureDismiss, in: harness.window, probe: probe)
        #expect(await Poll.until { harness.workspace.commit.failure == nil }, "the click closed the card")
        #expect(harness.workspace.commit.draft == "Subject")
        await harness.close()
    }

    @Test func editMessageGivesTheFieldTheKeyboard() async throws {
        let probe = CommitControlProbe()
        let harness = try await failed(probe: probe)
        harness.workspace.editorTabs.focusActiveEditor()
        #expect(await Poll.until { !(harness.window.firstResponder is CommitTextView) })
        try click(.failureEdit, in: harness.window, probe: probe)
        #expect(await Poll.until { harness.window.firstResponder is CommitTextView }, "the click focused the field")
        #expect(harness.workspace.commit.failure != nil, "the card stays")
        await harness.close()
    }
}
