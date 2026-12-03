import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `shell-*`), brief 27 round 2 pieces 1 and A: the Floating Glass
/// shell with the rail and the Claude sample, Kite Sky and High Contrast, light and dark: glass (`cacheDisplay` draws
/// the material without the desktop behind it), the system's Reduce Transparency, and the app's Transparency setting
/// off (both: the flat `ShellBackground` under the glow).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ShellSnapshotTests {
    /// How the shell is asked to draw: the system flag and the app setting, with the file-name suffix.
    private static let variants: [(system: Bool, setting: Bool, suffix: String)] = [
        (false, true, ""), (true, true, "-reduce-transparency"), (false, false, "-transparency-off"),
    ]

    private func render(
        _ theme: ThemeID,
        variant: (system: Bool, setting: Bool, suffix: String),
        in directory: URL
    ) async throws {
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let project = SnapshotProject(
                gitResult: .success(ProjectRailFixture.currentStatus),
                sessions: output.sessions(titles: ["claude — Kite", "zsh — Packages"])
            )
            project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
            let workspace = try #require(await project.open())
            let rail = ProjectRailFixture()
            await rail.pollOnce()
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.projectRail, rail.rail)
                .environment(\.palette, palette)
                .environment(\.reducesTransparency, variant.system)
                .environment(\.usesTransparency, variant.setting)
                .tint(palette.accent)
            let window = SnapshotRenderer.window(with: content, appearance: appearance)
            await project.expandPackages(in: workspace)
            await SnapshotSessions.openTabs(2, in: workspace.terminal)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(ClaudeCodeSampleOutput.sessionText)
            let name = "shell-\(theme.rawValue)" + variant.suffix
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
        for theme in RenderMatrix(suite: Self.self).themes([.kiteSky, .highContrast]) {
            for variant in Self.variants {
                try await render(theme, variant: variant, in: directory)
            }
        }
    }
}
