import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), Floating Glass piece C: the window of Fable's PNGs 06 / 07 (1440 × 900): no
/// file open, every terminal tab closed, the Changes tab of a folder that is not a git repository, as
/// `fgC-empty-<theme>-<light|dark>.png`; on the flat shell (`-flat`) and on glass. Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct FloatingGlassEmptySnapshotTests {
    private static let windowSize = NSSize(width: 1440, height: 900)
    /// The renders: the theme and whether the shell uses glass.
    private static let shots: [(theme: ThemeID, usesTransparency: Bool)] = [
        (.kiteSky, true), (.kiteSky, false), (.highContrast, true),
    ]

    private func render(_ theme: ThemeID, usesTransparency: Bool, in directory: URL) async throws {
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = SnapshotProject(gitResult: .failure(.notARepository), sessions: [FakeTerminalSession()])
            project.fixture.store.set(theme, for: AppSettings.appTheme)
            let workspace = try #require(await project.open())
            // The rail says what the window shows: not a repository, no terminal (brief 43 Peer 5 item 5).
            let rail = ProjectRailFixture(state: .notARepositoryWithoutTerminals)
            await rail.pollOnce()
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.projectRail, rail.rail)
                .environment(\.palette, palette)
                .environment(\.usesTransparency, usesTransparency)
                .tint(palette.accent)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.windowSize)
            workspace.sidebarTab = .changes
            _ = await Poll.until { !workspace.terminal.tabs.isEmpty }
            for tab in workspace.terminal.tabs {
                workspace.terminal.closeTab(id: tab.id)
            }
            _ = await Poll.until { workspace.branchLine != nil }
            let suffix = usesTransparency ? "" : "-flat"
            try await SnapshotRenderer.render(
                window, name: "fgC-empty-\(theme.rawValue)\(suffix)", appearance: appearanceName, in: directory
            )
            rail.stop()
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func emptyStates() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let themes = RenderMatrix(suite: Self.self).themes(Self.shots.map(\.theme))
        for shot in Self.shots where themes.contains(shot.theme) {
            try await render(shot.theme, usesTransparency: shot.usesTransparency, in: directory)
        }
    }
}
