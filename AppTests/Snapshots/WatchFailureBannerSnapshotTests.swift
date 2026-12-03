import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `watch-banner-<en|vi>-<light|dark>`) for brief 43 A5: the
/// watcher failure banner with its `~`-less sample path (the sample project is outside the home folder), no trailing
/// slash, and Retry before ×, in English and Vietnamese, over `project.yml` open in the editor.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct WatchFailureBannerSnapshotTests {
    nonisolated static let languages = ["en", "vi"]

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: WatchFailureBannerSnapshotTests.self)
            .languages(WatchFailureBannerSnapshotTests.languages)
    )
    func bannerWithRetry(language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let project = SnapshotProject(
                gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
                sessions: SnapshotSessions.threeTabs()
            )
            project.showsProjectYAML()
            let workspace = try #require(await project.open())
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.locale, Locale(identifier: language))
            let window = SnapshotRenderer.window(with: content, appearance: appearance)
            await workspace.select(SnapshotProject.selectedFile).value
            workspace.errors.report(SnapshotProject.watchFailure)
            await SnapshotSessions.openTabs(2, in: workspace.terminal)
            try await SnapshotRenderer.render(
                window, name: "watch-banner-\(language)", appearance: appearanceName, in: directory
            )
            await project.close()
            window.close()
        }
    }
}
