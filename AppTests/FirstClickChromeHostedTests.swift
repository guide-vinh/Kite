import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// UX1-12 in the real project window: the click that activates the window acts on the terminal pills, New Tab, the
/// rail's tiles, the file tree rows and the Changes rows (the view the window hits there accepts the first mouse, and
/// one click through `NSApp.sendEvent` selects), and never on the terminal or the editor text. The test app is never
/// active, so every click here is the activating one (`FirstClickProbe`). The selected tab's terminal is a real
/// (unstarted) terminal view of each engine (TE-MIG-03).
@MainActor
@Suite(.serialized)
struct FirstClickChromeHostedTests {
    private let scale = EnvironmentValues().uiScale

    /// A real (unstarted) terminal view of `engine`; `output` keeps its session alive.
    private func realTerminal(_ engine: TerminalEngineChoice) throws -> (view: NSView, output: SampleTerminalOutput) {
        let output = SampleTerminalOutput(engine: engine)
        let session = try #require(output.sessions(titles: ["zsh"]).first)
        return try (#require(session.view as? NSView), output)
    }

    /// The window with `terminal` as the first (selected) tab's terminal and three tabs open.
    private func shot(_ tab: SidebarTab, terminal: NSView) async throws -> BranchSnapshotWindow {
        var options = BranchSnapshotWindow.Options()
        options.sidebarTab = tab
        options.sessions = SnapshotSessions.threeTabTitles.enumerated().map { index, title in
            FakeTerminalSession(title: title, view: index == 0 ? terminal : NSView())
        }
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.orderFront(nil)
        await SnapshotSessions.openTabs(SnapshotSessions.threeTabTitles.count, in: shot.workspace.terminal)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return shot
    }

    /// The pills' frames in window coordinates, leading first: the hover probes (`HoverRecheckView`) behind them,
    /// the ones right above the terminal.
    private func pillFrames(above terminal: NSView, in window: NSWindow) throws -> [NSRect] {
        let host = try #require(terminal.superview)
        let terminalFrame = host.convert(host.bounds, to: nil)
        let panelLeading = terminalFrame.minX - Layout.terminalContentHorizontalPadding
        let probes = FirstClickProbe.views(of: HoverRecheckView.self, under: window.contentView)
        return probes.map { $0.convert($0.bounds, to: nil) }
            .filter { $0.minY >= terminalFrame.maxY && $0.minX >= panelLeading }
            .sorted { $0.minX < $1.minX }
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func thePillsAndNewTabTakeTheFirstClickAndThePillSelects(engine: TerminalEngineChoice) async throws {
        let (terminal, output) = try realTerminal(engine)
        defer { withExtendedLifetime(output) {} }
        let shot = try await shot(.files, terminal: terminal)
        let pills = try pillFrames(above: terminal, in: shot.window)
        try #require(pills.count == SnapshotSessions.threeTabTitles.count, "one probe per pill: \(pills)")
        for pill in pills {
            #expect(try FirstClickProbe.takesFirstClick(at: NSPoint(x: pill.midX, y: pill.midY), in: shot.window))
        }
        let last = try #require(pills.last)
        let newTab = NSPoint(
            x: last.maxX + scale.length(Layout.terminalPillSpacing) + scale.length(Layout.iconButtonSize) / 2,
            y: last.midY
        )
        #expect(try FirstClickProbe.takesFirstClick(at: newTab, in: shot.window), "New Tab")

        let tabs = shot.workspace.terminal
        #expect(tabs.selectedTabID == tabs.tabs.first?.id)
        try FirstClickProbe.click(at: NSPoint(x: last.midX, y: last.midY), in: shot.window)
        #expect(
            await Poll.until(timeout: .seconds(1)) { tabs.selectedTabID == tabs.tabs.last?.id },
            "one click selects"
        )
        await shot.close()
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func theTerminalDoesNotTakeTheFirstClick(engine: TerminalEngineChoice) async throws {
        let (terminal, output) = try realTerminal(engine)
        defer { withExtendedLifetime(output) {} }
        let shot = try await shot(.files, terminal: terminal)
        let point = FirstClickProbe.centre(of: terminal)
        let hit = try #require(FirstClickProbe.hit(at: point, in: shot.window))
        #expect(hit === terminal || hit.isDescendant(of: terminal), "\(engine): the terminal itself is hit: \(hit)")
        #expect(try !FirstClickProbe.takesFirstClick(at: point, in: shot.window), "\(engine)")
        await shot.close()
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func aTreeRowTakesTheFirstClickAndSelects(engine: TerminalEngineChoice) async throws {
        let (terminal, output) = try realTerminal(engine)
        defer { withExtendedLifetime(output) {} }
        let shot = try await shot(.files, terminal: terminal)
        let outline = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        let rows = shot.workspace.tree.rows
        try #require(rows.count > 2)
        for row in 0 ..< 3 {
            #expect(try FirstClickProbe.takesFirstClick(
                at: FirstClickProbe.centre(ofRow: row, in: outline),
                in: shot.window
            ))
        }
        #expect(shot.workspace.selection != rows[1].node.url)
        try FirstClickProbe.click(at: FirstClickProbe.centre(ofRow: 1, in: outline), in: shot.window)
        #expect(await Poll.until(timeout: .seconds(1)) { shot.workspace.selection == rows[1].node.url })
        await shot.close()
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func aChangesRowTakesTheFirstClickAndSelects(engine: TerminalEngineChoice) async throws {
        let (terminal, output) = try realTerminal(engine)
        defer { withExtendedLifetime(output) {} }
        let shot = try await shot(.changes, terminal: terminal)
        shot.workspace.changes.onOpen = nil // The fake project has no such files to show.
        let outline = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: shot.window.contentView))
        let last = outline.numberOfRows - 1 // A file row: the sections' headers and placeholder come first.
        let point = FirstClickProbe.centre(ofRow: last, in: outline)
        #expect(try FirstClickProbe.takesFirstClick(at: point, in: shot.window))
        #expect(shot.workspace.changes.selection.isEmpty)
        try FirstClickProbe.click(at: point, in: shot.window)
        #expect(await Poll.until(timeout: .seconds(1)) { shot.workspace.changes.selection.count == 1 })
        await shot.close()
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func aRailTileTakesTheFirstClick(engine: TerminalEngineChoice) async throws {
        let (terminal, output) = try realTerminal(engine)
        defer { withExtendedLifetime(output) {} }
        let shot = try await shot(.files, terminal: terminal)
        let content = try #require(shot.window.contentView)
        let titleRow = content.bounds.height - shot.window.contentLayoutRect.height
        let rows = ProjectRailDropTarget.rowFrames(
            count: 2, top: titleRow + scale.length(Layout.projectRailTopPadding),
            rowHeight: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileHeight),
            gap: Layout.projectRailTileScale(at: scale).length(Layout.projectRailTileGap)
        )
        let tile = NSPoint(x: scale.length(Layout.projectRailWidth) / 2, y: content.bounds.height - rows[1].midY)
        #expect(try FirstClickProbe.takesFirstClick(at: tile, in: shot.window))
        await shot.close()
    }

    @Test func theEditorTextDoesNotTakeTheFirstClick() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        harness.window.orderFront(nil)
        let editor = try #require(EditorTopProbe.textView(in: harness.window))
        let frame = try harness.editorFrame()
        let point = NSPoint(x: frame.midX, y: frame.midY)
        let hit = try #require(FirstClickProbe.hit(at: point, in: harness.window))
        #expect(hit === editor || hit.isDescendant(of: editor), "the editor itself is hit: \(hit)")
        #expect(try !FirstClickProbe.takesFirstClick(at: point, in: harness.window))
        await harness.close()
    }
}
