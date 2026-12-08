import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief TERMHIDE: the buttons that hide and show the terminal panel, in
/// the real project window, light English and dark Vietnamese: `hide-<state>-<width>-<en|vi>-<light|dark>.png` with the
/// panel shown, hidden, maximized and the Tabs layout at the minimum and a common width, and the split editor with an
/// overflowing strip at the minimum window (`hide-split-…`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalPanelButtonsSnapshotTests {
    enum State: String, CaseIterable, Sendable {
        case shown, hidden, maximized, tabs
    }

    private static let commonWidth: CGFloat = 1200
    private static let looks: [(language: String, name: String, appearance: NSAppearance.Name)] = [
        ("en", "light", .aqua), ("vi", "dark", .darkAqua),
    ]

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: State.allCases, [false, true])
    func projectWindow(state: State, isMinimum: Bool) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for look in Self.looks {
            let opened = await TerminalFirstWindow.open(
                size: .medium, language: look.language, appearance: look.appearance,
                width: isMinimum ? .minimum : .fixed(Self.commonWidth)
            )
            switch state {
            case .shown: break
            case .hidden: opened.workspace.toolWindows.hide(.terminal)
            case .maximized: opened.workspace.toggleTerminalMaximized()
            case .tabs: await opened.workspace.showTerminalsAsTabs().value
            }
            let width = isMinimum ? "min" : "1200"
            try await opened.render(
                name: "hide-\(state.rawValue)-\(width)-\(look.language)", appearance: look.name, in: directory
            )
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [false, true])
    func splitEditorWithAnOverflowingStrip(terminalVisible: Bool) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for look in Self.looks {
            let harness = try await ToolWindowsWindow.make(
                sidebarVisible: true, terminalVisible: terminalVisible, appearance: look.appearance,
                windowSize: NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base),
                files: ToolWindowsWindow.manyFiles,
                wrap: { AnyView($0.environment(\.locale, Locale(identifier: look.language))) }
            )
            await harness.splitTabsInHalf()
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                harness.window, name: "hide-split-\(terminalVisible ? "shown" : "hidden")-min-\(look.language)",
                appearance: look.name, in: directory
            )
            await harness.close()
        }
    }
}
