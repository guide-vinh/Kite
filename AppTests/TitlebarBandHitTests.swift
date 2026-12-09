import AppKit
@testable import Kite
import Testing

/// TITLEZOOM6 guard: every empty point of a project window's title band hits a window-drag view, in every layout, so
/// the title-band monitor runs the action read at the click (`TitlebarDoubleClickMonitor`). A point that hits bare
/// SwiftUI content instead is passed on, and AppKit runs the action it read at launch (hosted 48349275109: at win:420,8
/// above an editor tab the hit was the tab band's SwiftUI container, so Do Nothing and Minimize set live still zoomed).
///
/// The rows walked lie above and below every chip, pill and button of the band (they are 24-28 pt high, centred in the
/// 40 pt row): the strip above the panels, the panels' top edge, just inside it, and, where the editor's tab band is
/// the top row, just above its bottom. Only the traffic lights (controls) may keep a point. The real project window
/// (fakes only), offscreen, never ordered front. No accessibility lookup (ADR title-band-double-click-by-hit-test).
@MainActor
@Suite(.serialized)
struct TitlebarBandHitTests {
    /// Horizontal distance between two walked points.
    private static let step: CGFloat = 6
    private static let gutter = Layout.panelGutter
    /// Distance kept from a chip's or button's edge.
    private static let edgeMargin: CGFloat = 3

    @Test func splitWithoutAnEditorTab() async throws {
        let harness = try await make(files: [])
        try expectEmptyBand(in: harness, tabBandRow: true)
        await harness.close()
    }

    @Test func splitWithAnEditorTab() async throws {
        let harness = try await make()
        try expectEmptyBand(in: harness, tabBandRow: true)
        await harness.close()
    }

    @Test func splitEditorPanes() async throws {
        let harness = try await make(files: Array(ToolWindowsWindow.manyFiles.prefix(2)))
        await harness.splitTabsInHalf()
        try await settle(harness)
        try expectEmptyBand(in: harness, tabBandRow: true)
        await harness.close()
    }

    @Test func sidebarHidden() async throws {
        let harness = try await make(sidebarVisible: false)
        try expectEmptyBand(in: harness, tabBandRow: true)
        await harness.close()
    }

    @Test func tabsLayout() async throws {
        let harness = try await make()
        await harness.workspace.showTerminalsAsTabs().value
        try await settle(harness)
        try expectEmptyBand(in: harness, tabBandRow: true)
        await harness.close()
    }

    @Test func maximizedTerminal() async throws {
        let harness = try await make()
        harness.workspace.toggleTerminalMaximized()
        #expect(await Poll.until { harness.workspace.toolWindows.isMaximized })
        try await settle(harness)
        try expectEmptyBand(in: harness, tabBandRow: false)
        await harness.close()
    }

    private func make(
        sidebarVisible: Bool = true, files: [URL] = [ToolWindowsWindow.swiftFile]
    ) async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: sidebarVisible, terminalVisible: true,
            sessions: [FakeTerminalSession(view: FocusableView())], files: files
        )
        #expect(await Poll.until { !harness.workspace.terminal.tabs.isEmpty })
        try await settle(harness)
        return harness
    }

    private func settle(_ harness: ToolWindowsWindow) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        harness.window.layoutIfNeeded()
    }

    /// Walks the band's rows across the window; every point that is not a control must hit a window-drag view.
    private func expectEmptyBand(in harness: ToolWindowsWindow, tabBandRow: Bool) throws {
        let window = harness.window
        let contentView = try #require(window.contentView)
        let titlebarHeight = contentView.bounds.height - window.contentLayoutRect.height
        try #require(titlebarHeight > 0, "the content runs under a title bar")
        let band = TitlebarDoubleClickTarget.bandHeight(titlebarHeight: titlebarHeight, hasToolbar: window.toolbar != nil)
        var rows = [1, Self.gutter, Self.gutter + Self.edgeMargin]
        if tabBandRow {
            rows.append(Self.gutter + Layout.editorTabBandHeight.base - Self.edgeMargin)
        }
        var misses: [String] = []
        for top in rows where TitlebarDoubleClickTarget.isInBand(distanceFromTop: top, bandHeight: band) {
            for x in stride(from: Self.step / 2, to: window.frame.width, by: Self.step) {
                let hit = TitlebarDoubleClickMonitor.hit(at: NSPoint(x: x, y: window.frame.height - top), in: window)
                if !hit.isInControl, !hit.isDragArea {
                    misses.append("\(Int(x)),\(Int(top))")
                }
            }
        }
        #expect(misses.isEmpty, "band \(Int(band)): points that do not hit a window-drag view: \(misses)")
    }
}
