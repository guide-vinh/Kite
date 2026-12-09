import AppKit
@testable import Kite
import Testing

/// TITLEZOOM8 guard, the reverse of `TitlebarBandHitTests`: every tab chip, pill and button in a project window's
/// title band is what an accessibility hit test at its centre finds (or an element inside it), in Split, Tabs, editor
/// panes and the maximized terminal. The band's window-drag strips lie behind the chips; a strip SwiftUI counts in its
/// accessibility hit test answers with the band's group instead (hosted 48374471488, TT.fullscreen: "the editor
/// terminal tab ... hit lands elsewhere"), so a strip is hidden from accessibility (`WindowDragStrip`). The real
/// project window (fakes only), offscreen, never ordered front. Full screen needs a window on screen: the hosted
/// TT.fullscreen row covers it.
@MainActor
@Suite(.serialized)
struct TitlebarBandControlHitTests {
    /// Roles of the band's controls.
    private static let controlRoles: Set<String> = ["AXButton", "AXRadioButton", "AXCheckBox", "AXPopUpButton",
                                                    "AXMenuButton", "AXTab"]
    /// Parents walked up from the hit element.
    private static let ancestorLimit = 12
    /// The fewest controls each layout's band shows (a tab chip and a button at least).
    private static let minimumControls = 2

    @Test func splitWithAnEditorTab() async throws {
        let harness = try await make()
        await expectControlsHitThemselves(in: harness)
        await harness.close()
    }

    @Test func splitEditorPanes() async throws {
        let harness = try await make(files: Array(ToolWindowsWindow.manyFiles.prefix(2)))
        await harness.splitTabsInHalf()
        try await settle(harness)
        await expectControlsHitThemselves(in: harness)
        await harness.close()
    }

    @Test func tabsLayout() async throws {
        let harness = try await make()
        await harness.workspace.showTerminalsAsTabs().value
        try await settle(harness)
        await expectControlsHitThemselves(in: harness)
        await harness.close()
    }

    @Test func maximizedTerminal() async throws {
        let harness = try await make()
        harness.workspace.toggleTerminalMaximized()
        #expect(await Poll.until { harness.workspace.toolWindows.isMaximized })
        try await settle(harness)
        await expectControlsHitThemselves(in: harness)
        await harness.close()
    }

    private func make(files: [URL] = [ToolWindowsWindow.swiftFile]) async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: true,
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

    /// Each control whose centre lies in the band: the hit test at that centre finds it or an element inside it.
    private func expectControlsHitThemselves(in harness: ToolWindowsWindow) async {
        let window = harness.window
        LayoutElementCollector.enableAccessibility()
        var controls: [(object: NSObject, info: AccessibilityNodeInfo)] = []
        _ = await Poll.until {
            controls = bandControls(in: window)
            return controls.count >= Self.minimumControls
        }
        #expect(controls.count >= Self.minimumControls, "controls in the band: \(controls.map(\.info.label))")
        guard let contentView = window.contentView else {
            Issue.record("no content view")
            return
        }
        var misses: [String] = []
        for control in controls {
            let centre = CGPoint(x: control.info.screenFrame.midX, y: control.info.screenFrame.midY)
            let hit = contentView.accessibilityHitTest(centre) as? NSObject
            if !lands(hit, on: control.object) {
                let found = hit.map { AccessibilityNodeInfo(node: $0) }
                misses.append("\(control.info.role ?? "-") '\(control.info.label)' hit \(found?.role ?? "nothing") "
                    + "'\(found?.label ?? "")'")
            }
        }
        #expect(misses.isEmpty, "band controls an accessibility hit test does not find: \(misses)")
    }

    private func bandControls(in window: NSWindow) -> [(object: NSObject, info: AccessibilityNodeInfo)] {
        guard let contentView = window.contentView else { return [] }
        let titlebarHeight = contentView.bounds.height - window.contentLayoutRect.height
        let band = TitlebarDoubleClickTarget.bandHeight(titlebarHeight: titlebarHeight, hasToolbar: window.toolbar != nil)
        return AccessibilityNodeWalker.elements(in: window).filter { element in
            let frame = element.info.screenFrame
            guard let role = element.info.role, Self.controlRoles.contains(role), frame.width > 0 else { return false }
            return TitlebarDoubleClickTarget.isInBand(distanceFromTop: window.frame.maxY - frame.midY, bandHeight: band)
        }
    }

    /// Whether `hit` is `target` or lies inside it.
    private func lands(_ hit: NSObject?, on target: NSObject) -> Bool {
        var current = hit
        for _ in 0 ..< Self.ancestorLimit {
            guard let element = current else { return false }
            if element === target {
                return true
            }
            current = element.responds(to: NSSelectorFromString("accessibilityParent"))
                ? element.value(forKey: "accessibilityParent") as? NSObject
                : nil
        }
        return false
    }
}
