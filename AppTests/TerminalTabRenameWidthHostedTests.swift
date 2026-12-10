import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Rename Tab… then Return while the pointer rests on the strip (live row t05 T25, integ30 run 48604607482: the pill
/// read "ki…" at the old "zsh" width): the renamed pill takes the width of its new name. The strip keeps its pills'
/// widths while the pointer is in it (`TabStripWidthFreeze`) so a title a program changes does not re-flow it; a
/// rename is the user's own change, so the renamed pill is not held to its old slot.
@MainActor
@Suite(.serialized)
struct TerminalTabRenameWidthHostedTests {
    private static let width: CGFloat = 900
    /// Room below the header, where the pointer enters the window before it moves onto the strip.
    private static let height: CGFloat = 200
    private static let newName = "kitetabone"

    private func terminal() async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = ["zsh", "zsh"].map { FakeTerminalSession(title: $0) }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(2, in: terminal)
        if let last = terminal.tabs.last {
            terminal.select(id: last.id) // As after ⌘T: the pill renamed next is not the selected one.
        }
        return terminal
    }

    private func host(_ terminal: TerminalTabsViewModel) -> NSWindow {
        let content = TerminalTabBarView(viewModel: terminal)
            .environment(\.locale, Locale(identifier: "en"))
            .frame(height: Layout.terminalHeaderHeight.base)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        return HostingWindowFactory.makeWindow(
            with: content, size: NSSize(width: Self.width, height: Self.height), appearsKey: true
        )
    }

    /// The pills' frames in window coordinates, leading first (each pill's hover probe, `HoverRecheckView`).
    private func pillFrames(in window: NSWindow) -> [NSRect] {
        FirstClickProbe.views(of: HoverRecheckView.self, under: window.contentView)
            .map { $0.convert($0.bounds, to: nil) }
            .sorted { $0.minX < $1.minX }
    }

    private func mouseMoved(at point: NSPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0
        ))
    }

    /// The rename field's editor, once the field has the keyboard.
    private func fieldEditor(in window: NSWindow) -> NSTextView? {
        guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else {
            return nil
        }
        return editor
    }

    @Test func aRenamedPillShowsItsWholeNameWhileThePointerRestsOnTheStrip() async throws {
        let terminal = await terminal()
        let window = host(terminal)
        window.orderFront(nil)
        defer {
            terminal.terminateAll()
            window.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let first = try #require(terminal.panelTabs.first)
        let content = try #require(window.contentView)
        // The pointer enters below the strip, then rests on the first pill (the strip keeps its widths).
        try content.mouseEntered(with: mouseMoved(at: NSPoint(x: Self.width / 2, y: 1), in: window))
        let pill = try #require(pillFrames(in: window).first)
        try content.mouseMoved(with: mouseMoved(at: NSPoint(x: pill.midX, y: pill.midY), in: window))
        try await Task.sleep(for: SnapshotRenderer.settleTime)

        terminal.beginRename(id: first.id)
        #expect(await Poll.until { fieldEditor(in: window) != nil }, "the rename field has the keyboard")
        let editor = try #require(fieldEditor(in: window))
        editor.insertText(Self.newName, replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(first.customName == Self.newName)

        let natural = TerminalStripModels.naturalWidths(of: terminal.panelTabs, scale: .medium)[0]
        let model = TerminalStripModels.strip(width: Self.width, tabs: terminal.panelTabs, scale: .medium)
        try #require(!model.tabsOverflow, "the strip has room")
        let expected = model.width(ofNatural: natural)
        let fits = await Poll.until(timeout: Timing.terminalPillWidthInterval + .seconds(1)) {
            (pillFrames(in: window).first?.width ?? 0) >= expected - Layout.measureTolerance
        }
        let shown = pillFrames(in: window).first?.width ?? 0
        #expect(fits, "the renamed pill is \(shown) wide; \"\(Self.newName)\" needs \(expected)")
    }
}
