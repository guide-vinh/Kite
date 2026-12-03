import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `fs-*`) for the adjustable font sizes, light and dark: the
/// workspace window at the Small and Large sidebar text sizes, Large at the minimum window size in Vietnamese, the
/// editor and a real terminal view at the minimum (8) and maximum (36) code font size, and Settings > Appearance.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct FontSizeSnapshotTests {
    private static let swiftFile = SnapshotProject.root.appending(
        path: "WorkspaceSplitCoordinatorLayoutPersistenceTests.swift", directoryHint: .notDirectory
    )
    private static let terminalTitles = ["zsh — Kite", "zsh"]

    private func directory() throws -> URL {
        try #require(try SnapshotRenderer.outputDirectory())
    }

    /// The workspace with a file selected, opened and three terminal tabs, drawn with `size`'s sidebar typography.
    private func renderWorkspace(
        _ name: String,
        size: SidebarTextSize,
        windowSize: NSSize = SnapshotRenderer.windowSize,
        sidebarWidth: Double = Layout.sidebarDefaultWidth,
        locale: Locale = Locale(identifier: "en"),
        appearances: [(name: String, appearance: NSAppearance.Name)] = RenderMatrix(suite: FontSizeSnapshotTests.self)
            .appearances()
    ) async throws {
        let directory = try directory()
        for (appearanceName, appearance) in appearances {
            // Real (unstarted) terminal views with sample output, as `mw-*` (brief 43 Peer 5 item 4: they were blank).
            let output = SampleTerminalOutput()
            let status = GitStatusFactory.status(root: SnapshotProject.root)
            let project = SnapshotProject(
                gitResult: .success(status),
                sessions: output.sessions(titles: SnapshotSessions.threeTabTitles)
            )
            project.fixture.store.set(sidebarWidth, for: AppSettings.sidebarWidth) // Read at open.
            project.showsProjectYAML()
            let workspace = try #require(await project.open())
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.sidebarTypography, SidebarTypography.tokens(for: size))
                .environment(\.locale, locale)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: windowSize)
            await project.expandPackages(in: workspace)
            await workspace.select(SnapshotProject.selectedFile).value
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

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func workspaceAtSmallSidebarText() async throws {
        try await renderWorkspace("fs-workspace-small", size: .small)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func workspaceAtLargeSidebarText() async throws {
        try await renderWorkspace("fs-workspace-large", size: .large)
    }

    /// The layout check's picture: Large, Vietnamese, the smallest window, the sidebar at its minimum width.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func largeSidebarTextAtTheMinimumWindowInVietnamese() async throws {
        try await renderWorkspace(
            "fs-workspace-large-min-vi",
            size: .large,
            windowSize: NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base),
            sidebarWidth: Layout.sidebarMinWidth,
            locale: Locale(identifier: "vi")
        )
    }

    /// The editor (a Swift file) and a real SwiftTerm view with sample output, both at `fontSize` (set through
    /// the shared settings model, as View > Bigger / Smaller does).
    private func renderCode(_ name: String, fontSize: Double) async throws {
        let directory = try directory()
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let status = GitStatusFactory.status(root: SnapshotProject.root)
            let project = SnapshotProject(
                gitResult: .success(status),
                sessions: output.sessions(titles: Self.terminalTitles),
                extraInfos: [Self.swiftFile: FileInfo(
                    url: Self.swiftFile, isDirectory: false,
                    size: Int64(EditorSnapshotSample.swiftSource.utf8.count), modificationDate: nil
                )]
            )
            let workspace = try #require(await project.open())
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace),
                appearance: appearance
            )
            await SnapshotSessions.openTabs(Self.terminalTitles.count, in: workspace.terminal)
            project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1)
            )
            await workspace.select(Self.swiftFile).value
            workspace.terminal.appearance.codeFontSizes = CodeFontSizes(editor: fontSize, terminal: fontSize)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(matching: status)
            #expect(workspace.editorTabs.activeEditor?.document != nil)
            // The real terminal views are drawn on their own: through the window's capture SwiftTerm's glyphs
            // inherit another view's text matrix and come out upside down (`TerminalViewCapture`).
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory,
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            workspace.terminal.terminateAll()
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func editorAndTerminalAtTheMinimumSize() async throws {
        try await renderCode("fs-code-min", fontSize: Limits.minCodeFontSize)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func editorAndTerminalAtTheMaximumSize() async throws {
        try await renderCode("fs-code-max", fontSize: Limits.maxCodeFontSize)
    }

    /// Settings > Appearance with the new editor font size stepper and sidebar text size picker (English, light and
    /// dark; Vietnamese, light), fitted to its content like the Settings scene.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func settingsAppearanceTab() async throws {
        let directory = try directory()
        let variants: [(name: String, locale: String, appearances: [(name: String, appearance: NSAppearance.Name)])] = [
            ("fs-settings-appearance", "en", SnapshotRenderer.appearances),
            ("fs-settings-appearance-vi", "vi", [("light", .aqua)]),
        ]
        let matrix = RenderMatrix(suite: Self.self)
        let locales = variants.map(\.locale)
        for variant in variants where matrix.languages(locales).contains(variant.locale) {
            let matrix = matrix.with(language: variant.locale, in: locales)
            for (appearanceName, appearance) in matrix.appearances(variant.appearances) {
                let store = FakeSettingsStore()
                let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
                settings.sidebarTextSize = .large
                let view = SettingsView(
                    general: GeneralSettingsViewModel(store: store),
                    terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                    keymap: KeymapSettingsViewModel(store: store),
                    navigation: SettingsNavigationViewModel(selectedTab: .appearance)
                )
                .appTheme(settings)
                .environment(\.locale, Locale(identifier: variant.locale))
                let size = NSSize(width: Layout.settingsWindowWidth.base, height: Layout.settingsContentHeight.base)
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: size)
                try await SnapshotRenderer.render(window, name: variant.name, appearance: appearanceName, in: directory)
                window.close()
            }
        }
    }
}
