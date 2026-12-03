import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for the public README: Kite in the menu bar, light and dark,
/// `readme-menubar-<light|dark>.png`. The real panel (`MenuBarSessionsView`, Kite Sky, Medium, English) over the
/// mixed fixture (`MenuBarPanelFixture`: five sessions in harbor and lighthouse) hangs under Kite's open status item,
/// drawn with the icon the app would show for those sessions, in a menu bar on a desktop (`ReadmeMenuBarScene`). The
/// window is borderless, so the capture has no title bar.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ReadmeMenuBarSnapshotTests {
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func menuBar() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (name, appearance) in SnapshotRenderer.appearances {
            let fixture = MenuBarPanelFixture(state: .mixed)
            let panel = AnyView(
                MenuBarSessionsView(viewModel: fixture.viewModel, actions: .none, appName: "Kite")
                    .appTheme(TextSizeSnapshotTests.theme(.medium))
                    .environment(\.locale, Locale(identifier: "en"))
            )
            let panelSize = NSHostingView(rootView: panel).fittingSize
            let scene = ReadmeMenuBarScene(
                icon: ImageAssetName(menuBar: fixture.viewModel.iconState), panelSize: panelSize, panel: panel
            )
            #expect(fixture.viewModel.iconState == .attention)
            #expect(NSImage(named: scene.icon.rawValue) != nil) // The scene draws no item without it.
            let window = SnapshotRenderer.window(with: scene, appearance: appearance, size: scene.size)
            window.styleMask = [.borderless]
            window.setContentSize(scene.size)
            try await SnapshotRenderer.render(window, name: "readme-menubar", appearance: name, in: directory)
            window.close()
        }
    }
}
