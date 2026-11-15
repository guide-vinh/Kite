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
/// Known issue, as shipped: the closed window and its root hosting view (the window's whole SwiftUI graph) stay alive.
/// The `NSWindow` object is kept by AppKit after it was on screen (a window with only an `NSView` behaves the same,
/// `anAppKitOnlyWindowShownThenClosedIsAlsoKept`; one closed before it was ever on screen is released,
/// `aHostedWindowClosedAtOnceIsReleased`), and the kept shell holds its content controller, and so its graph. Neither
/// the app nor `HostingWindowFactory` drops that controller (Lead decision for UX1, review C m8: no teardown change
/// before the release), so the root's release stays under `withKnownIssue`. The `diagnostic…` tests drop the
/// controller in the test, which the app never does: they only show that no Kite object keeps the graph.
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
        await withKnownIssue("as shipped, the closed window keeps its content controller and so its root graph") {
            #expect(await released(opened.root, within: Self.knownIssueTimeout), "the window's root hosting view")
        }
        await withKnownIssue("AppKit keeps a closed test window that was on screen (an AppKit-only one too)") {
            #expect(await released(opened.window, within: Self.knownIssueTimeout), "the window")
        }
    }

    /// Diagnostic, not the shipped path: once the test drops the closed window's content controller, the root hosting
    /// view and its graph go, so no Kite object keeps them.
    @Test(arguments: [1, 2])
    func diagnosticTheRootGraphGoesOnlyOnceTheTestDropsTheController(projectCount: Int) async throws {
        let opened = try await openShowingEach(Array(ProjectWindowsFixture.all.prefix(projectCount)))
        await closeAndDrain(opened.window)
        (opened.window.object as? NSWindow)?.contentViewController = nil
        #expect(await released(opened.root), "the window's root hosting view and its graph")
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

    @Test func aHostedWindowClosedAtOnceIsReleased() async {
        var window: NSWindow? = SnapshotRenderer.window(with: Color.clear, appearance: .aqua)
        let weak = Weak(window)
        window?.close()
        window = nil
        await closeAndDrain(weak)
        #expect(await released(weak), "control: a plain hosted window, never on screen")
    }

    /// The window shell's retention is AppKit's: no SwiftUI, no Kite view, on screen for a moment, then closed.
    @Test func anAppKitOnlyWindowShownThenClosedIsAlsoKept() async {
        var window: NSWindow? = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        window?.isReleasedWhenClosed = false
        window?.orderFront(nil)
        let weak = Weak(window)
        try? await Task.sleep(for: SnapshotRenderer.settleTime) // Never cancelled here; nothing to report.
        window?.close()
        window = nil
        await closeAndDrain(weak)
        await withKnownIssue("AppKit keeps a closed test window that was on screen") {
            #expect(await released(weak, within: Self.knownIssueTimeout), "the AppKit-only window")
        }
    }

    /// Diagnostic, as above, without `ProjectWindowView` (the snapshot suites' shape): the content's graph is released
    /// once the test drops the kept window's controller.
    @Test func diagnosticAStandaloneContentGraphGoesOnlyOnceTheTestDropsTheController() async {
        var weak = Weak(nil)
        var root = Weak(nil)
        do {
            let fixture = WorkspaceFixture()
            let workspace = fixture.makeWorkspace(project: ProjectWindowsFixture.harbor)
            let window = SnapshotRenderer.window(with: ProjectWindowContent(viewModel: workspace), appearance: .aqua)
            try? await Task.sleep(for: SnapshotRenderer.settleTime)
            weak = Weak(window)
            root = Weak(window.contentView)
            window.close()
            workspace.close()
        }
        await closeAndDrain(weak)
        (weak.object as? NSWindow)?.contentViewController = nil
        #expect(await released(root), "the content's root hosting view and its graph")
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
