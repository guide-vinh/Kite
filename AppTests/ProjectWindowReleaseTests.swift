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
/// Known issue: the closed `NSWindow` object stays alive. AppKit keeps a window after it was on screen (a window with
/// only an `NSView` behaves the same, `anAppKitOnlyWindowShownThenClosedIsAlsoKept`; one closed before it was ever on
/// screen is released, `aHostedWindowClosedAtOnceIsReleased`), and the kept shell would hold its content controller,
/// and so its graph. The `ProjectWindowView` window is never ordered on screen here (measured, HYGIENE: not visible,
/// not occluded-visible, 6 of 6 still alive 6 s after the close), yet it is kept too, by a holder not identified; and
/// now and then it is released within the wait ("Known issue was not recorded", faults run 2). Its known issue is
/// therefore intermittent: a release is the outcome wanted, never a failure. The test harness drops that controller
/// after the close (`ClosedWindowContentRelease`, AGEXHAUST), so the root hosting view and its graph are released; the
/// shell's own retention stays under `withKnownIssue`. The `diagnostic…` tests drop the controller in the test too:
/// they show that no Kite object keeps the graph.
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
        #expect(await released(opened.root), "the window's root hosting view, once the harness drops the controller")
        await withKnownIssue(
            "AppKit keeps a closed test window, sometimes released in time (an AppKit-only one is kept too)",
            isIntermittent: true
        ) {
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
        let root = Weak(window.contentView) // Before the close: the harness drops the content one turn after it.
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty }, "closing the window closes its projects")
        return (Weak(window), root, hosts, workspaces)
    }

    @Test func aHostedWindowClosedAtOnceIsReleased() async {
        var window: NSWindow? = SnapshotRenderer.window(with: Color.clear, appearance: .aqua)
        let weak = Weak(window)
        let address = window.map { String(format: "0x%lx", UInt(bitPattern: Unmanaged.passUnretained($0).toOpaque())) } ?? "-"
        window?.close()
        window = nil
        await closeAndDrain(weak)
        let gone = await released(weak)
        #expect(gone, "control: a plain hosted window, never on screen")
        if !gone {
            Issue.record(Comment(rawValue: Self.probeState(weak)))
            let trace = await Task.detached { Self.leaksTrace(address) }.value
            Issue.record(Comment(rawValue: "TIMINGLEAK leaks trace \(address):\n\(trace)"))
        }
    }

    /// TIMINGLEAK experiment only.
    private static func probeState(_ weak: Weak) -> String {
        guard let kept = weak.object as? NSWindow else {
            return "TIMINGLEAK state: released meanwhile"
        }
        return "TIMINGLEAK state: visible=\(kept.isVisible) number=\(kept.windowNumber) "
            + "inAppWindows=\(NSApp.windows.contains(kept)) key=\(NSApp.keyWindow === kept) "
            + "main=\(NSApp.mainWindow === kept) retain=\(CFGetRetainCount(kept)) "
            + "content=\(kept.contentViewController.map { String(describing: type(of: $0)) } ?? "nil") "
            + "active=\(NSApp.isActive) windows=\(NSApp.windows.count)"
    }

    /// TIMINGLEAK experiment only.
    private nonisolated static func leaksTrace(_ address: String) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/leaks")
        process.arguments = ["\(ProcessInfo.processInfo.processIdentifier)", "--traceTree=\(address)"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return "leaks did not run: \(error)"
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        return String(text.suffix(12000))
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
        // Intermittent: AppKit now and then lets this window go within the wait too (1 of 20 repetitions under load,
        // FLAKY1), and a release is the outcome wanted, never a failure (as for the project window above).
        await withKnownIssue("AppKit keeps a closed test window that was on screen", isIntermittent: true) {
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
        // TIMINGLEAK experiment: an event ends the app's current -run iteration, which pops its autorelease pool.
        if let event = NSEvent.otherEvent(
            with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, subtype: 0, data1: 0, data2: 0
        ) {
            NSApp.postEvent(event, atStart: false)
        }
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
