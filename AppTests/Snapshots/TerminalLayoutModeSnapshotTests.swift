import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `termlayout-*`) of the terminal layout mode (ADR 2026-12-04
/// terminal-layout-mode): the panel with its "Show Terminals as Tabs" button (Split), every terminal as an editor tab
/// with "Show Terminals in Panel" and Maximize in the strip (Tabs, the panel hidden), and the editor area maximized.
/// Light English and dark Vietnamese, each at the default window size and at the minimum window width
/// (`Layout.windowMinWidth`), where the header's buttons must still fit.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalLayoutModeSnapshotTests {
    private static let variants: [(appearance: String, name: NSAppearance.Name, language: String)] = [
        ("light", .aqua, "en"), ("dark", .darkAqua, "vi"),
    ]
    private static let sizes: [(name: String, size: NSSize)] = [
        ("wide", BranchSnapshotWindow.windowSize),
        ("narrow", NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base + narrowExtraHeight)),
    ]
    /// Room above the minimum height so the panel shows a few terminal rows in the narrow render.
    private static let narrowExtraHeight: CGFloat = 180

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func bothModesAndTheMaximizedEditorArea() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for variant in Self.variants {
            for size in Self.sizes {
                try await render(variant: variant, size: size, in: directory)
            }
        }
    }

    private func render(
        variant: (appearance: String, name: NSAppearance.Name, language: String),
        size: (name: String, size: NSSize), in directory: URL
    ) async throws {
        var options = BranchSnapshotWindow.Options(theme: .kiteSky, size: .medium, appearance: variant.name)
        options.localeIdentifier = variant.language
        options.sessions = SnapshotSessions.threeTabs()
        options.contentSize = size.size
        let window = try #require(await BranchSnapshotWindow(options))
        let workspace = window.workspace
        await SnapshotSessions.openTabs(3, in: workspace.terminal)
        workspace.terminal.select(id: workspace.terminal.tabs[1].id)
        let name = "termlayout-\(size.name)-\(variant.language)"
        try await shot(window, "\(name)-split", variant.appearance, directory)
        await workspace.showTerminalsAsTabs().value
        #expect(workspace.terminal.panelTabs.isEmpty)
        try await shot(window, "\(name)-tabs", variant.appearance, directory)
        workspace.toolWindows.toggleEditorMaximized()
        try await shot(window, "\(name)-tabs-maximized", variant.appearance, directory)
        workspace.toolWindows.toggleEditorMaximized()
        await window.close()
    }

    private func shot(_ window: BranchSnapshotWindow, _ name: String, _ appearance: String, _ directory: URL)
        async throws
    {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await SnapshotRenderer.render(window.window, name: name, appearance: appearance, in: directory)
    }
}
