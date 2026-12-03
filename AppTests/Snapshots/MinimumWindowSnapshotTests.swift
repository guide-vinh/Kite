import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `mw-*`) for brief 24 A1: the workspace at the minimum window
/// (`Layout.windowMinWidth` × `Layout.windowMinHeight`) in Vietnamese, light and dark, at the Medium and Large sidebar
/// text sizes, with `project.yml` open (its YAML) under the watcher's error banner (with Retry) and three terminal
/// tabs showing sample output: the tab strip and the banner must be in the window. (The binary notice over Get Info at
/// this size is checked by `MinimumWindowLayoutTests`.)
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct MinimumWindowSnapshotTests {
    private static let size = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)

    private func render(_ name: String, textSize: SidebarTextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let status = GitStatusFactory.status(root: SnapshotProject.root)
            let project = SnapshotProject(
                gitResult: .success(status),
                sessions: output.sessions(titles: SnapshotSessions.threeTabTitles)
            )
            project.showsProjectYAML()
            let workspace = try #require(await project.open())
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.sidebarTypography, SidebarTypography.tokens(for: textSize))
                .environment(\.locale, Locale(identifier: "vi"))
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.size)
            await workspace.select(SnapshotProject.selectedFile).value
            workspace.errors.report(SnapshotProject.watchFailure)
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(matching: status)
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory,
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            workspace.terminal.terminateAll()
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func mediumAtTheMinimumWindowInVietnamese() async throws {
        try await render("mw-medium-min-vi", textSize: .medium)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func largeAtTheMinimumWindowInVietnamese() async throws {
        try await render("mw-large-min-vi", textSize: .large)
    }
}
