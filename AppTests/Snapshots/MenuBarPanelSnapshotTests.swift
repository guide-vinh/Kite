import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), steps 51, 52: the menu bar's AI sessions panel (`MenuBarSessionsView`) in its
/// states — empty (no project window: New AI Session disabled with its hint), one working session, mixed (working,
/// needs you, idle over two projects), many (the list scrolls), screenshot (the PO's 2026-11-21 screenshot: glyph
/// titles, a title equal to its project, no state change, one seen time), states (every state with a context: known
/// window, unknown window, none; a long name and branch) — at Medium and Extra Large, light and dark, English and
/// Vietnamese, as `s52-panel-<state>-<size>-<locale>-<light|dark>.png`; and the three menu bar icons
/// (`s51-icons-<light|dark>.png`). Render with `KITE_RENDER_FULL=1` for every combination.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct MenuBarPanelSnapshotTests {
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let margin: CGFloat = 24

    enum State: String, CaseIterable, Sendable {
        case empty, one, mixed, many, screenshot, states

        var languages: [String] {
            ["en", "vi"]
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled), arguments: State.allCases,
        RenderMatrix(suite: MenuBarPanelSnapshotTests.self).sizes(MenuBarPanelSnapshotTests.sizes)
    )
    func panel(state: State, size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self).with(size: size, in: Self.sizes)
        for language in matrix.languages(state.languages) {
            let matrix = matrix.with(language: language, in: state.languages)
            for (appearanceName, appearance) in matrix.appearances() {
                let window = Self.window(state: state, size: size, language: language, appearance: appearance)
                let name = "s52-panel-\(state.rawValue)-\(size.rawValue)-\(language)"
                try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
                window.close()
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func icons() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let view = MenuBarIconsSheet()
                .padding(Self.margin)
                .background(Color(nsColor: .windowBackgroundColor))
            let window = SnapshotRenderer.window(
                with: view, appearance: appearance, size: NSHostingView(rootView: view).fittingSize
            )
            try await SnapshotRenderer.render(window, name: "s51-icons", appearance: appearanceName, in: directory)
            window.close()
        }
    }

    /// Settings → General with the menu bar switch (the AI agents group's last row), English and Vietnamese.
    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func settingsRow() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for language in matrix.languages(Self.settingsLanguages) {
            let matrix = matrix.with(language: language, in: Self.settingsLanguages)
            for (appearanceName, appearance) in matrix.appearances() {
                let store = FakeSettingsStore()
                let view = GeneralSettingsView(viewModel: GeneralSettingsViewModel(store: store))
                    .padding(Layout.panelGutter)
                    .background { ShellGlassBackground() }
                    .appTheme(TextSizeSnapshotTests.theme(.medium, store: store))
                    .environment(MenuBarPanelFixture(state: .one).viewModel)
                    .environment(\.locale, Locale(identifier: language))
                let window = SnapshotRenderer.window(
                    with: view, appearance: appearance,
                    size: NSSize(
                        width: UITextSize.medium.scale.length(Layout.settingsWindowWidth),
                        height: Self.settingsPaneHeight
                    )
                )
                let name = "s51-settings-\(language)"
                try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
                window.close()
            }
        }
    }

    private static let settingsLanguages = ["en", "vi"]
    private static let settingsPaneHeight: CGFloat = 1250

    private static func window(
        state: State, size: UITextSize, language: String, appearance: NSAppearance.Name
    ) -> NSWindow {
        let fixture = MenuBarPanelFixture(state: state)
        let view = MenuBarSessionsView(viewModel: fixture.viewModel, actions: .none, appName: "Kite")
            .padding(margin)
            .background { ShellGlassBackground() }
            .appTheme(TextSizeSnapshotTests.theme(size))
            .environment(\.locale, Locale(identifier: language))
        let fitting = NSHostingView(rootView: view).fittingSize
        return SnapshotRenderer.window(with: view, appearance: appearance, size: fitting)
    }
}
