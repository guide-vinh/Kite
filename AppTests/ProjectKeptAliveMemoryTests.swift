import AppKit
import CoreKit
import Darwin
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Opt-in memory of kept-alive project views (UX1-01 fix round, `KITE_PERF_TESTS=1`; not part of `make test`): one
/// window holding three claimed projects, each with `treeFiles` tree rows, `changedFiles` Changes rows, an editor tab
/// on a long Swift file and a real (unstarted) terminal view, per engine (TE-MIG-03). The test host's resident size is
/// read with only the first project's views built (N=1), then after the other two were shown once and kept (N=3). The
/// workspaces (view models, sessions) exist in both cases, so the difference is the cost of two more kept view trees.
/// Prints `KITE-MEMORY` lines. Resident size moves with allocator caching: treat it as an order of magnitude.
@MainActor
@Suite(.serialized)
struct ProjectKeptAliveMemoryTests {
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    private static let treeFiles = 400
    private static let changedFiles = 150
    private static let sourceRepeats = 60
    private static let settle: Duration = .seconds(2)
    private static let bytesPerMegabyte = 1_048_576.0
    private let projects = [ProjectWindowsFixture.harbor, ProjectWindowsFixture.meadow, ProjectWindowsFixture.lantern]

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"), arguments: TerminalEngineChoice.allCases)
    func residentSizeOfOneAndThreeKeptProjects(engine: TerminalEngineChoice) async throws {
        let output = SampleTerminalOutput(engine: engine)
        let sessions = output.sessions(titles: projects.map(\.lastPathComponent))
        let changes = (0 ..< Self.changedFiles).map { GitStatusFactory.change(Self.name($0), worktree: .modified) }
        let fixture = ProjectWindowsFixture(
            sessions: sessions, gitResult: .success(GitStatusFactory.status(changes: changes, root: projects[0]))
        )
        try await fill(fixture)
        let id = fixture.windows.makeWindow(with: projects[2])
        fixture.windows.add(projects[1], to: id)
        fixture.windows.add(projects[0], to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        window.orderFrontRegardless()
        #expect(await Poll.until { projects.allSatisfy { fixture.workspace($0) != nil } }, "all three claimed")
        try await show(projects[0], fixture, id: id, window: window)
        output.feedSample()
        try await Task.sleep(for: Self.settle)
        let one = Self.residentBytes()

        for url in [projects[1], projects[2], projects[0]] {
            try await show(url, fixture, id: id, window: window)
        }
        output.feedSample()
        try await Task.sleep(for: Self.settle)
        let three = Self.residentBytes()
        print(String(
            format: "KITE-MEMORY %@ resident N=1 %.1f MB, N=3 %.1f MB, two more kept projects %.1f MB",
            engine.rawValue, one / Self.bytesPerMegabyte, three / Self.bytesPerMegabyte,
            (three - one) / Self.bytesPerMegabyte
        ))
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }

    /// Shows `url` and opens its editor file once its tree is listed.
    private func show(
        _ url: URL,
        _ fixture: ProjectWindowsFixture,
        id: ProjectWindowID,
        window: NSWindow
    ) async throws {
        fixture.windows.activate(url, in: id)
        #expect(await Poll.until { window.title.contains(url.lastPathComponent) })
        let workspace = try #require(fixture.workspace(url))
        #expect(await Poll.until { workspace.tree.rows.count == Self.treeFiles })
        if workspace.editorTabs.tabs.isEmpty {
            await workspace.editorTabs.open(url.appending(path: Self.name(0)), mode: .permanent)
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    private func fill(_ fixture: ProjectWindowsFixture) async throws {
        let source = String(repeating: EditorSnapshotSample.swiftSource + "\n", count: Self.sourceRepeats)
        for root in projects {
            let files = (0 ..< Self.treeFiles).map { FileNodeFactory.file(Self.name($0), in: root) }
            await fixture.workspace.lister.setChildren(files, of: root)
            fixture.workspace.textFiles.setText(
                source, at: root.appending(path: Self.name(0)), fingerprint: FakeTextFileService.fingerprint(1)
            )
        }
    }

    private static func name(_ index: Int) -> String {
        String(format: "File%04d.swift", index)
    }

    /// The test host's resident size (`mach_task_basic_info`), in bytes; 0 when it cannot be read.
    private static func residentBytes() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.resident_size) : 0
    }
}
