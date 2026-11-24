import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// POL2 (found by the LC2 harness): the Run segment's rows answer the accessibility press (AXPress, VoiceOver's
/// VO-Space) as a click does: a problem row opens its file at its line and column, a task row is selected (and runs
/// nothing). Through the real AX tree of a hosted project window (fakes only; no shell starts).
@MainActor
@Suite(.serialized)
final class RunPanelAccessibilityPressTests {
    /// The press an assistive app sends (AXPress), as SwiftUI's elements answer it.
    private static let pressSelector = "accessibilityPerformPress"
    private static let output = """
    Sources/Main.swift:2:9: error: cannot find 'x' in scope
    """
    private let project: URL

    init() throws {
        project = FileManager.default.temporaryDirectory
            .appending(path: "kite-run-press-" + UUID().uuidString, directoryHint: .isDirectory)
        let sources = project.appending(path: "Sources", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        try Data("let a = 1\nlet b = x\n".utf8).write(to: sources.appending(path: "Main.swift"))
    }

    deinit {
        // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
        try? FileManager.default.removeItem(at: project)
    }

    /// The project window on the Run segment, the build task run once with one problem parsed.
    private func make() async throws -> (RunPanelFixture, NSWindow) {
        let fixture = await RunPanelFixture(project: project, sidebarTab: .run)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: fixture.workspace), appearance: .aqua
        )
        window.orderFront(nil)
        #expect(await Poll.until { fixture.run.detection != nil }, "the first appearance detected the tasks")
        let session = fixture.nextSession()
        fixture.run.run(RunPanelFixture.build)
        session.lastOutput = Self.output
        session.simulateShellCommand(RunPanelFixture.command("make build", exitStatus: 1))
        await fixture.run.parseTask?.value
        #expect(fixture.run.latestRun?.problems?.rows.count == 1)
        fixture.workspace.sidebarTab = .run // The run may have shown the terminal.
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        LayoutElementCollector.enableAccessibility()
        window.layoutIfNeeded()
        return (fixture, window)
    }

    private func close(_ fixture: RunPanelFixture, _ window: NSWindow) {
        window.close()
        fixture.workspace.close()
    }

    @Test func pressingAProblemRowOpensItsFile() async throws {
        let (fixture, window) = try await make()
        defer { close(fixture, window) }
        let opened = CallRecorder<String>()
        fixture.run.openLocation = { url, line, column in
            opened.record("\(url.lastPathComponent) \(line) \(column)")
        }
        let row = try #require(await element(in: window) { $0.contains("Main.swift 2:9") }, "the problem row")
        press(row)
        #expect(opened.values == ["Main.swift 2 9"])
    }

    @Test func pressingATaskRowSelectsItAndRunsNothing() async throws {
        let (fixture, window) = try await make()
        defer { close(fixture, window) }
        let runs = fixture.fixture.sessionProvider.configurations.count
        let row = try #require(await element(in: window) { $0 == RunPanelFixture.lint.name }, "the lint row")
        press(row)
        #expect(await Poll.until { fixture.run.selection == .task(RunPanelFixture.lint.id) })
        #expect(fixture.fixture.sessionProvider.configurations.count == runs, "a press selects, it runs nothing")
    }

    // MARK: The AX tree

    /// The first SwiftUI element under `window` whose label matches, once the tree has it.
    private func element(in window: NSWindow, matching: @escaping (String) -> Bool) async -> NSObject? {
        var found: NSObject?
        _ = await Poll.until {
            var visited: Set<ObjectIdentifier> = []
            found = window.contentView.flatMap { Self.find(in: $0, matching: matching, visited: &visited) }
            return found != nil
        }
        return found
    }

    /// A depth-first walk of views (subviews and accessibility children) and SwiftUI elements (their children).
    private static func find(
        in object: NSObject, matching: (String) -> Bool, visited: inout Set<ObjectIdentifier>
    ) -> NSObject? {
        guard visited.insert(ObjectIdentifier(object)).inserted else { return nil }
        let children: [Any]
        if let view = object as? NSView {
            children = (view.accessibilityChildren() ?? []) + view.subviews
        } else {
            let info = AccessibilityNodeInfo(node: object)
            if matching(info.label) {
                return object
            }
            children = info.children
        }
        for case let child as NSObject in children {
            if let hit = find(in: child, matching: matching, visited: &visited) {
                return hit
            }
        }
        return nil
    }

    /// Sends the element the accessibility press, as VoiceOver's VO-Space does.
    private func press(_ node: NSObject) {
        let selector = NSSelectorFromString(Self.pressSelector)
        #expect(node.responds(to: selector), "the element answers the press")
        _ = node.perform(selector)
    }
}
