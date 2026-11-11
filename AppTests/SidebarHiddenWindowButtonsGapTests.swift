import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 43 A7, hosted: with the sidebar hidden the traffic lights never touch the editor panel. Either they sit over
/// the panel's top row (its leading edge before the close button: no rail) or the panel starts after the zoom button
/// by at least the gap the buttons keep between themselves (measured: close to minimize). Every text size with no
/// rail, the collapsed and the expanded rail, a file open or the empty state; every theme at Medium.
@MainActor
struct SidebarHiddenWindowButtonsGapTests {
    enum Rail: CaseIterable {
        case none
        case collapsed
        case expanded
    }

    private static let tolerance: CGFloat = 0.5

    @MainActor
    private struct Hosted {
        let project: SnapshotProject
        let window: NSWindow
        let rail: ProjectRailFixture?

        func close() async {
            rail?.stop()
            await project.close()
            window.close()
        }
    }

    private func host(theme: ThemeID, size: UITextSize, rail: Rail, fileOpen: Bool) async throws -> Hosted {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let store = project.fixture.store
        store.set(size, for: AppSettings.uiTextSize)
        store.set(theme, for: AppSettings.appTheme)
        store.set(false, for: AppSettings.sidebarVisible) // Read at open.
        project.showsProjectYAML()
        let workspace = try #require(await project.open())
        let railSettings = FakeSettingsStore()
        railSettings.set(rail == .expanded, for: AppSettings.projectRailIsExpanded)
        let railFixture = rail == .none ? nil : ProjectRailFixture(settings: railSettings)
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, railFixture?.rail)
            .appTheme(appearance)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        if fileOpen {
            await workspace.select(SnapshotProject.selectedFile).value
        }
        #expect(!workspace.toolWindows.isSidebarVisible)
        window.layoutIfNeeded()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        return Hosted(project: project, window: window, rail: railFixture)
    }

    /// The editor (main) panel's rounded rectangle in window coordinates: the topmost floating panel.
    private func mainPanelFrame(in window: NSWindow) -> NSRect? {
        var pending = window.contentView.map { [$0] } ?? []
        var frames: [NSRect] = []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let panel = view as? FloatingPanelView, !panel.isHiddenOrHasHiddenAncestor {
                frames.append(panel.convert(panel.panelFrame, to: nil))
            }
            pending += view.subviews
        }
        return frames.max { $0.maxY < $1.maxY }
    }

    private func frame(of button: NSWindow.ButtonType, in window: NSWindow) throws -> NSRect {
        let view = try #require(window.standardWindowButton(button))
        return view.convert(view.bounds, to: nil)
    }

    private func check(theme: ThemeID, size: UITextSize, rail: Rail, fileOpen: Bool) async throws {
        let hosted = try await host(theme: theme, size: size, rail: rail, fileOpen: fileOpen)
        let context = "\(theme) \(size) rail \(rail) file \(fileOpen)"
        let close = try frame(of: .closeButton, in: hosted.window)
        let minimize = try frame(of: .miniaturizeButton, in: hosted.window)
        let zoom = try frame(of: .zoomButton, in: hosted.window)
        let spacing = minimize.minX - close.maxX
        let panel = try #require(mainPanelFrame(in: hosted.window), "\(context): no main panel")
        let lightsOverPanel = panel.minX < close.minX
        let gap = panel.minX - zoom.maxX
        #expect(lightsOverPanel || gap >= spacing - Self.tolerance, "\(context): panel \(panel), zoom \(zoom)")
        if rail == .collapsed {
            #expect(!lightsOverPanel, "\(context): the rail puts the lights before the panel")
            #expect(abs(gap - Layout.windowButtonsPanelGap) <= Self.tolerance, "\(context): gap \(gap)")
        }
        await hosted.close()
    }

    @Test(arguments: UITextSize.allCases, Rail.allCases)
    func lightsKeepTheirGapAtEveryTextSize(size: UITextSize, rail: Rail) async throws {
        for fileOpen in [true, false] {
            try await check(theme: .kiteSky, size: size, rail: rail, fileOpen: fileOpen)
        }
    }

    @Test(arguments: ThemeID.allCases)
    func lightsKeepTheirGapInEveryTheme(theme: ThemeID) async throws {
        try await check(theme: theme, size: .medium, rail: .collapsed, fileOpen: true)
    }
}
