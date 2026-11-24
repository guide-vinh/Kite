import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Opt-in cost of an in-window project switch (UX1-01, `KITE_PERF_TESTS=1`; not part of `make test`): the real
/// `ProjectWindowView` holding two projects, each with a file tree of `treeFiles` rows, `changedFiles` rows in
/// Changes, an editor tab on a long Swift file and a real (unstarted) terminal view of each engine (TE-MIG-03) with
/// sample output. Each switch
/// (harbor → meadow → harbor, `runs` times) is timed from `ProjectWindowsModel.activate` until the window's title
/// names the other project and the window has drawn (`displayIfNeeded`): SwiftUI applies the switch in one main-thread
/// update, so the title changes when the views are ready. Prints `KITE-SWITCH` lines: every switch, then min / median
/// / max, and expects the median within the brief's budget of one click to a visible result in about 100 ms
/// (`budgetMilliseconds`, review A m8). Numbers in
/// `docs/slp/reports/UX1-peer-1.md` (before UX1-01: about 160 ms, Debug).
@MainActor
@Suite(.serialized)
struct ProjectSwitchCostTests {
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    private static let runs = 10
    /// The brief's budget for one click to a visible result.
    private static let budgetMilliseconds = 100.0
    private static let treeFiles = 400
    private static let changedFiles = 150
    private static let sourceRepeats = 60
    private static let check: Duration = .milliseconds(1)
    private static let millisecondsPerSecond = 1000.0
    private static let attosecondsPerMillisecond = 1e15
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"), arguments: TerminalEngineChoice.allCases)
    func switchingAndBackIsTimed(engine: TerminalEngineChoice) async throws {
        let output = SampleTerminalOutput(engine: engine)
        let sessions = output.sessions(titles: ["harbor", "meadow"])
        let fixture = ProjectWindowsFixture(sessions: sessions, gitResult: .success(Self.status(root: harbor)))
        try await fill(fixture)
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        window.orderFrontRegardless()
        let views = try (
            harbor: #require(output.realSessions[0].view as? NSView),
            meadow: #require(output.realSessions[1].view as? NSView)
        )
        try await prepare(fixture, id: id, window: window, output: output, views: views)

        var times: [Double] = []
        for _ in 1 ... Self.runs {
            for url in [meadow, harbor] {
                try await times.append(timeSwitch(to: url, in: window, fixture: fixture, id: id))
            }
        }
        for (index, time) in times.enumerated() {
            print(String(format: "KITE-SWITCH %@ switch %d: %.1f ms", engine.rawValue, index + 1, time))
        }
        print(
            "KITE-SWITCH \(engine) switch shown and drawn (ms): \(Self.spread(times)),"
                + " budget \(Self.budgetMilliseconds) ms"
        )
        let median = try #require(Self.median(times))
        #expect(median < Self.budgetMilliseconds, "\(engine) median \(median) ms")
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }

    /// Both projects' tree, git status and editor file.
    private func fill(_ fixture: ProjectWindowsFixture) async throws {
        let source = String(repeating: EditorSnapshotSample.swiftSource + "\n", count: Self.sourceRepeats)
        for root in [harbor, meadow] {
            let files = (0 ..< Self.treeFiles).map { FileNodeFactory.file(Self.name($0), in: root) }
            await fixture.workspace.lister.setChildren(files, of: root)
            fixture.workspace.textFiles.setText(
                source, at: root.appending(path: Self.name(0)), fingerprint: FakeTextFileService.fingerprint(1)
            )
        }
    }

    /// Shows both projects once (each opens its terminal tab and its editor file), with the sample output fed.
    private func prepare(
        _ fixture: ProjectWindowsFixture,
        id: ProjectWindowID,
        window _: NSWindow,
        output: SampleTerminalOutput,
        views: (harbor: NSView, meadow: NSView)
    ) async throws {
        for (url, terminal) in [(harbor, views.harbor), (meadow, views.meadow)] {
            fixture.windows.activate(url, in: id)
            #expect(await Poll.until { terminal.window != nil })
            let workspace = try #require(fixture.workspace(url))
            #expect(await Poll.until { workspace.tree.rows.count == Self.treeFiles })
            #expect(await Poll.until { workspace.changes.presentation?.sections.isEmpty == false })
            await workspace.editorTabs.open(url.appending(path: Self.name(0)), mode: .permanent)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
        }
        output.feedSample()
        fixture.windows.activate(harbor, in: id)
        #expect(await Poll.until { views.harbor.window != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    /// Milliseconds from `activate` until the window's title names `url`'s project and the window has drawn.
    private func timeSwitch(
        to url: URL,
        in window: NSWindow,
        fixture: ProjectWindowsFixture,
        id: ProjectWindowID
    ) async throws -> Double {
        let clock = ContinuousClock()
        let start = clock.now
        fixture.windows.activate(url, in: id)
        while !window.title.contains(url.lastPathComponent) {
            try await Task.sleep(for: Self.check)
        }
        window.displayIfNeeded()
        let elapsed = clock.now - start
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return Self.milliseconds(elapsed)
    }

    private static func milliseconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) * millisecondsPerSecond
            + Double(duration.components.attoseconds) / attosecondsPerMillisecond
    }

    private static func median(_ values: [Double]) -> Double? {
        let sorted = values.sorted()
        return sorted.isEmpty ? nil : sorted[sorted.count / 2]
    }

    private static func spread(_ values: [Double]) -> String {
        let sorted = values.sorted()
        guard let low = sorted.first, let high = sorted.last, let median = median(values) else {
            return "none"
        }
        return String(format: "min %.1f, median %.1f, max %.1f, n %d", low, median, high, sorted.count)
    }

    private static func name(_ index: Int) -> String {
        String(format: "File%04d.swift", index)
    }

    private static func status(root: URL) -> GitRepositoryStatus {
        let changes = (0 ..< changedFiles).map { GitStatusFactory.change(name($0), worktree: .modified) }
        return GitStatusFactory.status(changes: changes, root: root)
    }
}
