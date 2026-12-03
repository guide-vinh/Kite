import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), brief N1b: Settings → General's whole pane with the Updates group at the
/// bottom, English and Vietnamese, light and dark:
/// - `n1-updates-settings-<medium|extraLarge>-<en|vi>-<light|dark>.png`: a build with an updater (a fake), the switch
///   on with its "once a day, the release feed only" hint;
/// - `n1-updates-settings-unavailable-medium-<en|vi>-<light|dark>.png`: a build without one (Debug), the hint says
///   updates are off in this build.
/// Fakes only (in-memory settings, `FakeUpdateChecker`): nothing touches the network.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct UpdatesSettingsSnapshotTests {
    private static let paneHeight: CGFloat = 1000
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    nonisolated static let languages = ["en", "vi"]

    private func render(
        size: UITextSize, language: String, checker: (any UpdateChecking)?, name: String, matrix: RenderMatrix
    ) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let factor = size.scale.factor
        for (appearanceName, appearance) in matrix.appearances() {
            let store = FakeSettingsStore()
            let view = GeneralSettingsView(viewModel: GeneralSettingsViewModel(store: store))
                .environment(UpdatesViewModel(store: store, checker: checker))
                .padding(Layout.panelGutter)
                .background { ShellGlassBackground() }
                .appTheme(TextSizeSnapshotTests.theme(size))
                .environment(\.locale, Locale(identifier: language))
            let window = SnapshotRenderer.window(
                with: view, appearance: appearance,
                size: NSSize(
                    width: (Layout.settingsWindowWidth.base * factor).rounded(),
                    height: (Self.paneHeight * factor).rounded()
                )
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: UpdatesSettingsSnapshotTests.self)
            .pairs(UpdatesSettingsSnapshotTests.sizes, UpdatesSettingsSnapshotTests.languages)
    )
    func withAnUpdater(size: UITextSize, language: String) async throws {
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        try await render(
            size: size, language: language, checker: FakeUpdateChecker(),
            name: "n1-updates-settings-\(size.rawValue)-\(language)", matrix: matrix
        )
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: UpdatesSettingsSnapshotTests.self)
            .languages(UpdatesSettingsSnapshotTests.languages)
    )
    func withoutAnUpdater(language: String) async throws {
        try await render(
            size: .medium, language: language, checker: nil,
            name: "n1-updates-settings-unavailable-medium-\(language)",
            matrix: RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        )
    }
}
