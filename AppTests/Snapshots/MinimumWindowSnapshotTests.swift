import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `mw-*`) for brief 24 A1: the workspace at the minimum window
/// (`Layout.windowMinWidth` × `Layout.windowMinHeight`) in Vietnamese, light and dark, at the Medium and Large sidebar
/// text sizes, with a binary file open (the notice over Get Info) under the error banner and three terminal tabs:
/// the tab strip and both banners must be in the window, Get Info clipped below them.
@MainActor
struct MinimumWindowSnapshotTests {
    private static let size = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)

    private func render(_ name: String, textSize: SidebarTextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let project = SnapshotProject(
                gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
                sessions: SnapshotSessions.threeTabs()
            )
            let workspace = try #require(await project.open())
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.sidebarTypography, SidebarTypography.tokens(for: textSize))
                .environment(\.locale, Locale(identifier: "vi"))
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.size)
            await workspace.select(SnapshotProject.selectedFile).value
            workspace.errors.report(FileSystemError.watchFailed(SnapshotProject.root))
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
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
