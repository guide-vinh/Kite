import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import TerminalKit
import Testing

/// G11 (FR-TERM-100), the image viewer in a real project window (harbor, its terminal a `FocusableView`; fakes only, no
/// shell): nothing shows before the user's request and the terminal keeps the keyboard; a ⌘-click's request shows the
/// decoded image beside the terminal within `clickToImageBudget` and the viewer takes the keyboard; → steps to the next
/// printed image; Esc closes it and the terminal has the keyboard again. The terminal keeps its size meanwhile. Two
/// hosted windows in all (fewer per test process).
@MainActor
@Suite(.serialized)
struct TerminalImageViewerHostedTests {
    /// From the request (what a ⌘-click hands the App) to the decoded image's preview in the window: one SwiftUI state
    /// change, the (fake) decode and a layout pass. Measured locally in the report; the budget leaves room for a
    /// loaded runner.
    private static let clickToImageBudget: TimeInterval = 1.0
    private static let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])
    private static let right = Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [])
    private static let harbor = ProjectWindowsFixture.harbor
    private static let shot = URL(filePath: "/tmp/kite-renders/shot.png")
    private static let next = URL(filePath: "/tmp/kite-renders/next.png")

    @MainActor
    private struct Host {
        let fixture: ProjectWindowsFixture
        let window: NSWindow
        let terminal: FocusableView
        let session: FakeTerminalSession
        let workspace: WorkspaceViewModel
    }

    private func host() async throws -> Host {
        let terminal = FocusableView()
        let session = FakeTerminalSession(title: "harbor", view: terminal)
        let fixture = ProjectWindowsFixture(target: .newWindow, sessions: [session])
        try fixture.workspace.images.setImage(width: 320, height: 200, fileSize: 2048, for: Self.shot)
        try fixture.workspace.images.setImage(width: 200, height: 320, fileSize: 2048, for: Self.next)
        let id = fixture.windows.makeWindow(with: Self.harbor)
        let window = SnapshotRenderer.window(
            with: ProjectWindowView(
                windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
            ),
            appearance: .aqua
        )
        window.makeKeyAndOrderFront(nil)
        #expect(await Poll.until { fixture.workspace(Self.harbor)?.terminal.tabs.count == 1 })
        #expect(await Poll.until { window.firstResponder === terminal }, "harbor's terminal has the keyboard")
        let workspace = try #require(fixture.workspace(Self.harbor))
        return Host(fixture: fixture, window: window, terminal: terminal, session: session, workspace: workspace)
    }

    private func request(_ host: Host) {
        host.workspace.showTerminalImage(TerminalImageRequest(
            fileURL: Self.shot, fileExists: true, projectRoot: Self.harbor, sessionID: host.session.id, action: .view
        ))
    }

    /// True once the window's accessibility tree holds the viewer's image preview.
    private static func previewIsShown(in window: NSWindow) async -> Bool {
        let label = String(localized: "preview.image.label", table: "Preview")
        return await AccessibilityElementFinder.element(labelled: label, in: window) != nil
    }

    private func close(_ host: Host) async {
        host.window.close()
        #expect(await Poll.until { host.fixture.workspaces.isEmpty })
    }

    @Test func onlyTheRequestOpensItArrowsStepAndEscGivesTheKeyboardBack() async throws {
        let host = try await host()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(!host.workspace.imageViewer.isOpen, "nothing opens on its own")
        #expect(host.window.firstResponder === host.terminal, "no focus steal")
        let terminalSize = host.terminal.frame.size
        request(host)
        #expect(await Self.previewIsShown(in: host.window), "the image preview is in the window")
        #expect(await Poll.until { host.window.firstResponder !== host.terminal }, "the viewer has the keyboard")
        #expect(host.terminal.frame.size == terminalSize, "the terminal keeps its size")
        let underPane = host.terminal.convert(
            NSPoint(x: host.terminal.bounds.maxX - 4, y: host.terminal.bounds.midY), to: nil
        )
        let leftSide = host.terminal.convert(NSPoint(x: 4, y: host.terminal.bounds.midY), to: nil)
        // `hitTest` takes a point in the content view's superview, which has the window's coordinates.
        let contentView = try #require(host.window.contentView)
        let hitUnder = try #require(contentView.hitTest(underPane))
        #expect(!hitUnder.isDescendant(of: host.terminal), "the pane is above the terminal")
        let hitLeft = contentView.hitTest(leftSide)
        #expect(hitLeft?.isDescendant(of: host.terminal) == true, "the terminal's left side still takes clicks")
        host.workspace.imageViewer.takeFiles([Self.shot, Self.next], around: Self.shot)
        try await SheetProbe().press(Self.right, in: host.window)
        #expect(await Poll.until { host.workspace.imageViewer.image?.url == Self.next }, "→ shows the next image")
        try await SheetProbe().press(Self.escape, in: host.window)
        #expect(await Poll.until { !host.workspace.imageViewer.isOpen }, "Esc closed the viewer")
        #expect(await Poll.until { host.window.firstResponder === host.terminal }, "back to the terminal")
        await close(host)
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func theImageShowsWithinTheBudget() async throws {
        let host = try await host()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let start = ContinuousClock.now
        request(host)
        #expect(await Self.previewIsShown(in: host.window))
        let latency = ContinuousClock.now - start
        print("[TerminalImageViewerHostedTests] click to image: \(latency)") // The report's number.
        #expect(latency < .seconds(Self.clickToImageBudget), "click to image \(latency)")
        await close(host)
    }
}
