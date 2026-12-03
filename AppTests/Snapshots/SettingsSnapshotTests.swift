import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), Floating Glass piece D: the Settings window (680 × 520, the real
/// `SettingsView`) for every tab (Keymap included), in English and Vietnamese, light and dark, as
/// `fgD-settings-<tab>-<theme><variant>-<locale>-<light|dark>.png`: Kite Sky on glass, Kite Sky with Reduce
/// Transparency, and High Contrast. Fakes only (in-memory settings, a fixed font list, the engine view model).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SettingsSnapshotTests {
    private struct Variant {
        let theme: ThemeID
        let suffix: String
        var reducesTransparency = false
    }

    nonisolated static let languages = ["en", "vi"]

    private static let variants = [
        Variant(theme: .kiteSky, suffix: ""),
        Variant(theme: .kiteSky, suffix: "-reduce-transparency", reducesTransparency: true),
        Variant(theme: .highContrast, suffix: ""),
    ]

    /// The hosting content size: the window minus its title bar (as `SettingsView` sizes it; the frame is 680 × 520).
    private static let contentSize = NSSize(
        width: Layout.settingsWindowWidth.base,
        height: Layout.settingsContentHeight.base
    )

    private func render(
        _ tab: SettingsTab,
        language: String,
        in directory: URL
    ) async throws {
        // Always full (`RenderMatrix.alwaysFullSuites`): text-dense, every variant is kept.
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        let themes = matrix.themes(Self.variants.map(\.theme))
        for variant in Self.variants where themes.contains(variant.theme) {
            for (appearanceName, appearance) in matrix.appearances() {
                let store = FakeSettingsStore()
                store.set(variant.theme, for: AppSettings.appTheme)
                let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
                let view = SettingsView(
                    general: GeneralSettingsViewModel(store: store),
                    terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                    keymap: KeymapSettingsViewModel(store: store),
                    navigation: SettingsNavigationViewModel(selectedTab: tab)
                )
                .environment(\.reducesTransparency, variant.reducesTransparency)
                .appTheme(settings)
                .environment(TerminalEngineSettingsViewModel(store: store))
                .environment(TerminalBehaviorSettingsViewModel(store: store))
                .environment(Self.notifications(store)) // General's AI agents group (step 50 X3c).
                .environment(\.locale, Locale(identifier: language))
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.contentSize)
                let name = "fgD-settings-\(tab.rawValue)-\(variant.theme.rawValue)\(variant.suffix)-\(language)"
                try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
                window.close()
            }
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled), arguments: SettingsTab.allCases,
        RenderMatrix(suite: SettingsSnapshotTests.self).languages(SettingsSnapshotTests.languages)
    )
    func settingsTab(tab: SettingsTab, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await render(tab, language: language, in: directory)
    }

    /// Not the app's size: one pane's whole body (the panel and its groups, on the shell) in a 900 pt tall host, so the
    /// rows below the fold (Shell's Option as Meta and scrollback) are in a render too. Kite Sky, light and dark.
    @Test(
        .enabled(if: SnapshotRenderer.isEnabled), arguments: SettingsTab.allCases,
        RenderMatrix(suite: SettingsSnapshotTests.self).languages(SettingsSnapshotTests.languages)
    )
    func wholePane(tab: SettingsTab, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let store = FakeSettingsStore()
            let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
            let terminal = TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister())
            let view = Group {
                switch tab {
                case .general: GeneralSettingsView(viewModel: GeneralSettingsViewModel(store: store))
                case .editor:
                    EditorSettingsView(editor: settings.editor, general: GeneralSettingsViewModel(store: store))
                case .appearance: AppearanceSettingsView(appearance: settings)
                case .terminal: TerminalSettingsView(viewModel: terminal)
                case .shell: ShellSettingsView()
                case .keymap: KeymapSettingsView(viewModel: KeymapSettingsViewModel(store: store))
                }
            }
            .padding(Layout.panelGutter)
            .background { ShellGlassBackground() }
            .appTheme(settings)
            .environment(TerminalEngineSettingsViewModel(store: store))
            .environment(TerminalBehaviorSettingsViewModel(store: store))
            .environment(Self.notifications(store))
            .environment(\.locale, Locale(identifier: language))
            let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.fullPaneSize)
            let name = "fgD-settings-\(tab.rawValue)-full-\(language)"
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }

    /// The background notification rows' view model over fakes (macOS not asked yet).
    private static func notifications(_ store: FakeSettingsStore) -> TerminalNotificationSettingsViewModel {
        TerminalNotificationSettingsViewModel(
            store: store, poster: FakeLocalNotificationPoster(status: .notDetermined), opener: FakeExternalURLOpener()
        )
    }

    /// The host of the `-full` renders: the Settings width, tall enough for the longest pane.
    private static let fullPaneSize = NSSize(width: Layout.settingsWindowWidth.base, height: 900)
}
