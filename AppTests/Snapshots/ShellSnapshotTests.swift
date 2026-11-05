import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `shell-*`), brief 27 round 2 piece 1: the Floating Glass shell
/// with the rail and the Claude sample, Kite Sky and High Contrast, light and dark, with Reduce Transparency off
/// (glass; `cacheDisplay` draws the material without the desktop behind it) and on (the flat `ShellBackground`).
@MainActor
struct ShellSnapshotTests {
    private func render(_ theme: ThemeID, reducesTransparency: Bool, in directory: URL) async throws {
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let output = SampleTerminalOutput()
            let project = SnapshotProject(
                gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
                sessions: output.sessions(titles: ["claude — Kite", "zsh — Packages"])
            )
            project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
            let workspace = try #require(await project.open())
            let rail = ProjectRailFixture()
            await rail.pollOnce()
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.projectRail, rail.rail)
                .environment(\.palette, palette)
                .environment(\.reducesTransparency, reducesTransparency)
                .tint(palette.accent)
            let window = SnapshotRenderer.window(with: content, appearance: appearance)
            await project.expandPackages(in: workspace)
            await SnapshotSessions.openTabs(2, in: workspace.terminal)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(ClaudeCodeSampleOutput.sessionText)
            let name = "shell-\(theme.rawValue)" + (reducesTransparency ? "-reduce-transparency" : "")
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory,
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            rail.stop()
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func shellGlassAndReduceTransparency() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for theme in [ThemeID.kiteSky, .highContrast] {
            for reduces in [false, true] {
                try await render(theme, reducesTransparency: reduces, in: directory)
            }
        }
    }
}
