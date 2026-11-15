import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// UX1-01 check: closing a project window that kept its projects' views alive (`ProjectSlotHost`, an `NSHostingView`
/// per project with the slot's whole environment) releases every project's hosting view (and its SwiftUI graph) and
/// each project's `WorkspaceViewModel`.
///
/// Known issue, older than UX1-01: the closed window itself and its root hosting view stay alive, also for a window
/// that hosts `ProjectWindowContent` alone (no `ProjectWindowView`, no slot) and with the `ProjectWindowView` from
/// before UX1-01. A plain hosted window is released (`controlAPlainHostedWindowIsReleased`). Recorded with
/// `withKnownIssue`, so these expectations report when the retention is fixed.
@MainActor
@Suite(.serialized)
struct ProjectWindowReleaseTests {
    private final class Weak {
        weak var object: AnyObject?

        init(_ object: AnyObject?) {
            self.object = object
        }
    }

    private static let releaseTimeout: Duration = .seconds(10)
    /// Shorter for the known issue (it is expected to time out).
    private static let knownIssueTimeout: Duration = .seconds(2)

    @Test(arguments: [1, 2])
    func closingTheWindowReleasesItsViewsAndWorkspaces(projectCount: Int) async throws {
        let urls = Array(ProjectWindowsFixture.all.prefix(projectCount))
        let opened = try await openShowingEach(urls)
        #expect(opened.slotHosts.count >= projectCount, "one hosting view per shown project at least")

        await closeAndDrain(opened.window)
        for host in opened.slotHosts {
            #expect(await released(host), "a project's hosting view")
        }
        for workspace in opened.workspaces {
            #expect(await released(workspace), "a project's workspace")
        }
        await withKnownIssue("a closed project window and its root hosting view stay alive (older than UX1-01)") {
            #expect(await released(opened.window, within: Self.knownIssueTimeout), "the window")
            #expect(await released(opened.root, within: Self.knownIssueTimeout), "the window's root hosting view")
        }
    }

    /// Opens the real `ProjectWindowView` holding `urls`, shows each once (so each has its slot built) and returns
    /// weak references to the window, its hosting views and the workspaces. Nothing strong outlives this function
    /// except what the window and the fixture's registry hold.
    private func openShowingEach(
        _ urls: [URL]
    ) async throws -> (window: Weak, root: Weak, slotHosts: [Weak], workspaces: [Weak]) {
        let fixture = ProjectWindowsFixture(sessions: urls.map { FakeTerminalSession(title: $0.lastPathComponent) })
        let id = fixture.windows.makeWindow(with: urls[0])
        for url in urls.dropFirst() {
            fixture.windows.add(url, to: id)
        }
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        for url in urls {
            fixture.windows.activate(url, in: id)
            #expect(await Poll.until { window.title.contains(url.lastPathComponent) })
            #expect(await Poll.until { fixture.workspace(url)?.terminal.tabs.count == 1 })
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let hosts = Self.hostingViews(in: window).map(Weak.init)
        let workspaces = urls.map { Weak(fixture.workspace($0)) }
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty }, "closing the window closes its projects")
        return (Weak(window), Weak(window.contentView), hosts, workspaces)
    }

    @Test func controlAPlainHostedWindowIsReleased() async {
        var window: NSWindow? = SnapshotRenderer.window(with: Color.clear, appearance: .aqua)
        let weak = Weak(window)
        window?.close()
        window = nil
        await closeAndDrain(weak)
        #expect(await released(weak), "control: a plain hosted window")
    }

    /// The known issue without `ProjectWindowView`: a window hosting `ProjectWindowContent` alone stays alive too.
    @Test func aStandaloneContentWindowIsAlsoRetained() async {
        var weak = Weak(nil)
        do {
            let fixture = WorkspaceFixture()
            let workspace = fixture.makeWorkspace(project: ProjectWindowsFixture.harbor)
            let window = SnapshotRenderer.window(with: ProjectWindowContent(viewModel: workspace), appearance: .aqua)
            try? await Task.sleep(for: SnapshotRenderer.settleTime)
            weak = Weak(window)
            window.close()
            workspace.close()
        }
        await closeAndDrain(weak)
        await withKnownIssue("a closed window hosting ProjectWindowContent stays alive (older than UX1-01)") {
            #expect(await released(weak, within: Self.knownIssueTimeout), "the standalone content window")
        }
    }

    private func closeAndDrain(_ window: Weak) async {
        (window.object as? NSWindow)?.close()
        // The main run loop turns while this task sleeps: deferred teardown and autorelease pools drain.
        try? await Task.sleep(for: SnapshotRenderer.settleTime) // Never cancelled here; nothing to report.
    }

    private func released(_ reference: Weak, within timeout: Duration = releaseTimeout) async -> Bool {
        await Poll.until(timeout: timeout) { reference.object == nil }
    }

    private static func hostingViews(in window: NSWindow) -> [NSView] {
        var found: [NSView] = []
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if view is NSHostingView<AnyView> {
                found.append(view)
            }
            pending += view.subviews
        }
        return found
    }
}
