import AppKit
@testable import Kite
import SwiftUI
import Testing

/// TITLEZOOM5: the empty title band of the Welcome and Settings windows is a window-drag view, so the title-band
/// monitor runs the action read at the click. Before, the band was bare SwiftUI content over the glass shell: the hit
/// test found the hosting view, the monitor passed the click on and AppKit ran the action it had read at launch (hosted
/// diag 48343414796 showed it for the project window's sidebar row). Each window is built offscreen, as the snapshot
/// tests build it (never ordered front), with its real chrome (`.welcome`: transparent title bar over the content).
@MainActor
struct TitlebarDoubleClickWindowsTests {
    /// Points in the band, from the window's top-left corner (x below zero counts from the right edge).
    private static let bandPoints: [CGPoint] = [CGPoint(x: 200, y: 8), CGPoint(x: 300, y: 24), CGPoint(x: -60, y: 16)]

    @Test func welcomeTitleBandIsEmpty() async throws {
        let fixture = WorkspaceFixture()
        let picker = ProjectPickerViewModel(
            store: fixture.store,
            picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: []),
            appName: "Kite",
            logger: WorkspaceFixture.logger,
            restoresOpenProjects: false,
            version: AppVersion(version: "0.6", build: "27")
        )
        let settings = AppearanceSettingsViewModel(store: fixture.store, appearanceApplier: FakeAppearanceApplier())
        let size = NSSize(
            width: Layout.welcomeWindowWidth.base,
            height: Layout.contentFrameHeight(windowHeight: Layout.welcomeWindowHeight.base)
        )
        let view = WelcomeView(viewModel: picker)
            .ignoresSafeArea()
            .frame(width: size.width, height: size.height)
            .windowChrome(.welcome, title: picker.windowTitle)
            .appTheme(settings)
        let window = HostingWindowFactory.makeWindow(with: view, size: size, appearance: .aqua)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try expectEmptyBand(in: window)
    }

    @Test func settingsTitleBandIsEmpty() async throws {
        let store = FakeSettingsStore()
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let view = SettingsView(
            general: GeneralSettingsViewModel(store: store),
            terminal: TerminalSettingsViewModel(appearance: appearance, fontLister: FakeMonospacedFontLister()),
            keymap: KeymapSettingsViewModel(store: store),
            navigation: SettingsNavigationViewModel(selectedTab: .general)
        )
        .appTheme(appearance)
        .environment(TerminalEngineSettingsViewModel(store: store))
        .environment(TerminalBehaviorSettingsViewModel(store: store))
        let size = NSSize(width: Layout.settingsWindowWidth.base, height: Layout.settingsContentHeight.base)
        let window = HostingWindowFactory.makeWindow(with: view, size: size, appearance: .aqua)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try expectEmptyBand(in: window)
    }

    /// The window runs its content under a transparent title bar, and every band point hits a window-drag view.
    private func expectEmptyBand(in window: NSWindow) throws {
        try #require(window.styleMask.contains(.fullSizeContentView), "the content runs under the title bar")
        let contentView = try #require(window.contentView)
        let titlebarHeight = contentView.bounds.height - window.contentLayoutRect.height
        try #require(titlebarHeight > 0, "a title bar over the content")
        for point in Self.bandPoints {
            let x = point.x < 0 ? window.frame.width + point.x : point.x
            let location = NSPoint(x: x, y: window.frame.height - point.y)
            let hit = TitlebarDoubleClickMonitor.hit(at: location, in: window)
            #expect(hit.isDragArea, "win:\(Int(point.x)),\(Int(point.y)) hits \(hit), not the drag strip")
            #expect(TitlebarDoubleClickTarget.isEmpty(hit))
        }
    }
}
