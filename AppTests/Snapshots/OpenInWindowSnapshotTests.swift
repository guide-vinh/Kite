import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), brief 42c: the Settings window on General with the "Open projects in" row,
/// Medium and Extra Large text, English and Vietnamese, light and dark (`general-open-in-<size>-<lang>-<appearance>`),
/// and one project window holding three projects in its rail, the second one active
/// (`open-in-window-three-projects-<appearance>`). Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct OpenInWindowSnapshotTests {
    private nonisolated static let sizes: [(name: String, size: UITextSize)] = [
        ("medium", .medium), ("extra-large", .extraLarge),
    ]
    nonisolated static let languages = ["en", "vi"]

    /// The (size index, locale) pairs of the matrix.
    nonisolated static var generalPaneCases: [(Int, String)] {
        let textSizes = sizes.map(\.size)
        return RenderMatrix(suite: OpenInWindowSnapshotTests.self).pairs(textSizes, languages)
            .compactMap { size, language in
                textSizes.firstIndex(of: size).map { ($0, language) }
            }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: generalPaneCases)
    func generalPane(sizeIndex: Int, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let (sizeName, size) = Self.sizes[sizeIndex]
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes.map(\.size), language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let store = FakeSettingsStore()
            let settings = TextSizeSnapshotTests.theme(size, store: store)
            let view = SettingsView(
                general: GeneralSettingsViewModel(store: store),
                terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                keymap: KeymapSettingsViewModel(store: store),
                navigation: SettingsNavigationViewModel(selectedTab: .general)
            )
            .appTheme(settings)
            .environment(TerminalEngineSettingsViewModel(store: store))
            .environment(\.locale, Locale(identifier: language))
            let scale = size.scale
            let contentSize = NSSize(
                width: scale.length(Layout.settingsWindowWidth),
                height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
            )
            let window = SnapshotRenderer.window(with: view, appearance: appearance, size: contentSize)
            let name = "general-open-in-\(sizeName)-\(language)"
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func aWindowWithThreeProjects() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let fixture = ProjectWindowsFixture()
            let id = fixture.windows.makeWindow(with: ProjectWindowsFixture.harbor)
            fixture.windows.add(ProjectWindowsFixture.meadow, to: id)
            fixture.windows.add(ProjectWindowsFixture.lantern, to: id)
            fixture.windows.activate(ProjectWindowsFixture.meadow, in: id)
            let sleeper = FakeSleeper()
            let rail = ProjectRailViewModel(
                source: fixture.workspaces, switcher: fixture.coordinator, revealer: FakeFileRevealer(),
                pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: fixture.store,
                announcer: FakeProjectRailAnnouncer(), logger: WorkspaceFixture.logger,
                sleep: { try await sleeper.sleep($0) }
            )
            let view = ProjectWindowView(
                windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces,
                rail: rail
            )
            .appTheme(TextSizeSnapshotTests.theme(.medium, store: fixture.store))
            let window = SnapshotRenderer.window(with: ZStack { view }, appearance: appearance)
            #expect(await Poll.until { rail.items.count == 3 })
            try await SnapshotRenderer.render(
                window, name: "open-in-window-three-projects", appearance: appearanceName, in: directory
            )
            rail.poller?.stop()
            window.close()
            fixture.close()
        }
    }
}
