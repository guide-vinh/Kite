import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The terminal panel's two buttons in the real project window (fakes only), each clicked once through
/// `NSApp.sendEvent`: the editor strip's toggle and the panel header's Hide. Checks who has the keyboard afterwards,
/// the
/// maximized panel, the Tabs layout (neither button), and the toggle's place at the minimum window, with split panes
/// and an overflowing strip.
///
/// A button is found by the `WindowMoveBlockerView` behind it (no accessibility tree without an assistive client).
@MainActor
@Suite(.serialized)
struct TerminalPanelButtonsHostedTests {
    private static let minimumSize = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)
    private let side = Layout.iconButtonSize.base

    private func make(
        files: [URL] = [ToolWindowsWindow.swiftFile], terminalVisible: Bool = true,
        size: NSSize = SnapshotRenderer.windowSize
    ) async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: terminalVisible, windowSize: size,
            sessions: [FakeTerminalSession(view: FocusableView())], files: files
        )
        harness.window.orderFront(nil)
        if terminalVisible {
            #expect(await Poll.until { !harness.workspace.terminal.tabs.isEmpty })
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return harness
    }

    /// The shown buttons with a move blocker (not the chips), in window coordinates, leading first.
    private func buttons(in harness: ToolWindowsWindow, topRow: Bool) -> [NSRect] {
        harness.window.layoutIfNeeded()
        let rowBottom = harness.contentBounds.maxY - Layout.editorTabBandHeight.base
        return FirstClickProbe.views(of: WindowMoveBlockerView.self, under: harness.window.contentView)
            .filter { $0.dragSource == nil && !$0.isHiddenOrHasHiddenAncestor }
            .map { $0.convert($0.bounds, to: nil) }
            .filter { ($0.midY > rowBottom) == topRow && $0.width > 0 }
            .sorted { $0.minX < $1.minX }
    }

    /// The editor strip's toggle: the last button of the top row, at the window content's trailing end.
    private func toggle(in harness: ToolWindowsWindow) throws -> NSRect {
        let frame = try #require(buttons(in: harness, topRow: true).last, "the toggle is in the top row")
        #expect(frame.width == side && frame.height == side, "\(frame)")
        let trailing = harness.contentBounds.maxX - Layout.panelGutter - Layout.editorTabBandTrailingInset.base
        #expect(abs(frame.maxX - trailing) <= 1, "\(frame) ends at \(trailing)")
        return frame
    }

    private func click(_ frame: NSRect, in harness: ToolWindowsWindow) throws {
        try FirstClickProbe.click(at: NSPoint(x: frame.midX, y: frame.midY), in: harness.window)
    }

    private func isShown(_ shown: Bool, in harness: ToolWindowsWindow) async -> Bool {
        await Poll.until { harness.workspace.toolWindows.isTerminalVisible == shown }
    }

    private func giveKeyboard(to owner: TerminalPanelButtonsTests.Owner, in harness: ToolWindowsWindow) async throws {
        switch owner {
        case .terminal:
            let view = try #require(harness.workspace.terminal.selectedTab?.hostedView)
            #expect(harness.window.makeFirstResponder(view))
        case .editor:
            #expect(await Poll.until { harness.editorFrame() != nil })
            let content = try #require(harness.window.contentView)
            #expect(harness.window.makeFirstResponder(HostedEditor.firstTextView(in: content)))
        case .sidebar:
            harness.workspace.toggleToolWindow(.files)
            #expect(await Poll.until { harness.window.firstResponder is NSTableView })
        }
    }

    @Test(arguments: TerminalPanelButtonsTests.Owner.allCases, [true, false])
    func oneClickHidesAndTheEditorHasTheKeyboard(
        owner: TerminalPanelButtonsTests.Owner,
        fromHeader: Bool
    ) async throws {
        let harness = try await make()
        try await giveKeyboard(to: owner, in: harness)
        let button = try fromHeader
            ? #require(buttons(in: harness, topRow: false).last, "Hide is in the panel's header")
            : toggle(in: harness)
        try click(button, in: harness)
        #expect(await isShown(false, in: harness), "one click hides")
        #expect(await Poll.until { harness.window.firstResponder is NSTextView }, "the editor has the keyboard")
        #expect(buttons(in: harness, topRow: false).isEmpty, "the header is gone")

        try click(toggle(in: harness), in: harness)
        #expect(await isShown(true, in: harness), "one click shows")
        let terminal = harness.workspace.terminal.selectedTab?.hostedView
        #expect(await Poll.until { harness.window.firstResponder === terminal }, "and focuses the terminal")
        await harness.close()
    }

    @Test func withNoFileOpenTheToggleIsThereAndTheTreeGetsTheKeyboard() async throws {
        let harness = try await make(files: [])
        try await giveKeyboard(to: .terminal, in: harness)
        try click(toggle(in: harness), in: harness)
        #expect(await isShown(false, in: harness))
        #expect(await Poll.until { harness.window.firstResponder is NSTableView }, "not nobody")
        _ = try toggle(in: harness)
        await harness.close()
    }

    @Test func hideInTheMaximizedHeaderRestoresTheLayoutWithoutThePanel() async throws {
        let harness = try await make()
        harness.workspace.toggleTerminalMaximized()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let hide = try #require(buttons(in: harness, topRow: true).last, "Hide is in the maximized header")
        try click(hide, in: harness)
        #expect(await isShown(false, in: harness))
        #expect(!harness.workspace.toolWindows.isMaximized)
        #expect(harness.workspace.toolWindows.isSidebarVisible)
        #expect(await Poll.until { harness.window.firstResponder is NSTextView })
        _ = try toggle(in: harness)
        await harness.close()
    }

    @Test func theTabsLayoutHasNeitherButton() async throws {
        let harness = try await make(files: [])
        #expect(buttons(in: harness, topRow: true).count == 1)
        #expect(buttons(in: harness, topRow: false).count == 1)
        await harness.workspace.showTerminalsAsTabs().value
        #expect(harness.workspace.terminal.showsTerminalsAsTabs)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let trailing = harness.contentBounds.maxX - Layout.panelGutter - Layout.editorTabBandTrailingInset.base
        // A terminal tab's Chat control may have a blocker too, never at the toggle's place.
        #expect(buttons(in: harness, topRow: true).allSatisfy { $0.maxX < trailing - 1 })
        #expect(buttons(in: harness, topRow: false).isEmpty)
        await harness.close()
    }

    /// The right pane's strip, the narrowest one, shows a whole chip (its "×" too) before its "»" button. `others`: the
    /// top row's buttons before the toggle, which are the left "»", the right "»" and Info.
    private func expectAWholeChipBeforeTheRightOverflowButton(others: [NSRect], in harness: ToolWindowsWindow) {
        #expect(others.count == 3, "\(others)")
        guard others.count == 3 else { return }
        let chips = FirstClickProbe.views(of: WindowMoveBlockerView.self, under: harness.window.contentView)
            .filter { $0.dragSource != nil && !$0.isHiddenOrHasHiddenAncestor }
            .map { $0.convert($0.bounds, to: nil) }
        #expect(
            chips.contains { $0.minX >= others[0].maxX && $0.maxX <= others[1].minX + 1 },
            "\(chips) between \(others[0]) and \(others[1])"
        )
    }

    /// Minimum window, split panes, every strip overflowing: one toggle, at the same place, over no other button, and
    /// it
    /// takes the click in both states.
    @Test(arguments: [false, true])
    func theToggleFitsTheMinimumWindow(isSplit: Bool) async throws {
        let harness = try await make(files: ToolWindowsWindow.manyFiles, size: Self.minimumSize)
        if isSplit {
            await harness.splitTabsInHalf()
            for pane in EditorPane.allCases {
                #expect(harness.workspace.editorTabs.tabs(in: pane).count == ToolWindowsWindow.manyFiles.count / 2)
            }
            try await Task.sleep(for: SnapshotRenderer.settleTime)
        }
        for shown in [false, true] {
            let frame = try toggle(in: harness)
            let others = buttons(in: harness, topRow: true).dropLast()
            if isSplit {
                expectAWholeChipBeforeTheRightOverflowButton(others: Array(others), in: harness)
            }
            #expect(others.allSatisfy { !$0.intersects(frame) }, "\(others) clear of \(frame)")
            try click(frame, in: harness)
            #expect(await isShown(shown, in: harness))
            try await Task.sleep(for: SnapshotRenderer.settleTime)
        }
        await harness.close()
    }
}
