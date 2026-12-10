import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Real clicks on the terminal header's pills (FR-TERM-17), sent through `NSWindow.sendEvent`: a double-click shows
/// the rename field with the name selected; Return commits, Escape cancels. (A synthetic single click does not reach
/// the pill's `onTapGesture` in a test window, with or without the double tap: measured; see the step 43 report.)
@MainActor
@Suite(.serialized)
struct TerminalTabRenameClickTests {
    private static let size = NSSize(width: 640, height: Layout.terminalHeaderHeight.base)
    /// How long the synthetic mouse button stays down (its up event's timestamp is after its down event's).
    private static let pressDuration: TimeInterval = 0.05

    private struct Strip {
        let terminal: TerminalTabsViewModel
        let window: NSWindow
    }

    /// Two pills with short titles, each at its natural width (UX2-02). `standIn`: see `window(with:standIn:)`.
    private func strip(standIn: NSView? = nil) async -> Strip {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = [FakeTerminalSession(title: "zsh — a"), FakeTerminalSession(title: "zsh — b")]
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(2, in: terminal)
        // A key window's double click: both clicks ordinary. The test app is never active, so without this every click
        // would be a window-activating one, which the pills take (UX1-12) but SwiftUI never counts as a double tap.
        let content = TerminalTabBarView(viewModel: terminal)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .environment(\.takesFirstClicks, false)
        let window = window(with: content, standIn: standIn)
        window.orderFront(nil)
        try? await Task.sleep(for: SnapshotRenderer.settleTime) // Only a pause; a cancelled sleep changes nothing.
        return Strip(terminal: terminal, window: window)
    }

    /// The strip's window. With a `standIn` (an AppKit view standing in for the terminal view), the strip is an
    /// `NSHostingView` beside the stand-in in a plain content view: added to the hosting controller's view instead,
    /// the stand-in makes SwiftUI log the fault "Adding '…' as a subview of NSHostingController.view is not
    /// supported"; hosted inside the SwiftUI content, it keeps the rename field from getting the keyboard (measured).
    private func window(with content: some View, standIn: NSView?) -> NSWindow {
        guard let standIn else {
            return SnapshotRenderer.window(with: content, appearance: .aqua, size: Self.size)
        }
        let window = KeyAppearanceWindow(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none // As `HostingWindowFactory`: no open animation that never ends offscreen.
        window.appearance = NSAppearance(named: .aqua)
        let root = NSView(frame: NSRect(origin: .zero, size: Self.size))
        let host = NSHostingView(rootView: content)
        host.frame = root.bounds
        host.autoresizingMask = [.width, .height]
        root.addSubview(host)
        root.addSubview(standIn)
        window.contentView = root
        return window
    }

    /// The centre of pill `index` in window coordinates (bottom-left origin): the pills are natural-width (UX2-02), so
    /// their frames are read from each pill's hover probe (`HoverRecheckView`, one behind every pill).
    private func pillCentre(_ index: Int, in window: NSWindow) throws -> NSPoint {
        let root = try #require(window.contentView)
        let pills = probes(in: root).map { $0.convert($0.bounds, to: nil) }.sorted { $0.minX < $1.minX }
        let pill = try #require(pills.indices.contains(index) ? pills[index] : nil)
        return NSPoint(x: pill.midX, y: pill.midY)
    }

    private func probes(in view: NSView) -> [NSView] {
        (view is HoverRecheckView ? [view] : []) + view.subviews.flatMap(probes(in:))
    }

    /// One click: the mouse-up is queued first (it ends the tracking loop the mouse-down starts), then the mouse-down
    /// goes through `NSWindow.sendEvent` (as `TopRowHarness.click`).
    private func click(at point: NSPoint, count: Int, in window: NSWindow) throws {
        let pressed = ProcessInfo.processInfo.systemUptime
        for type in [NSEvent.EventType.leftMouseUp, .leftMouseDown] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: type == .leftMouseUp ? pressed + Self.pressDuration : pressed,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: count,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
            if type == .leftMouseUp {
                window.postEvent(event, atStart: false)
            } else {
                window.sendEvent(event)
            }
        }
    }

    private func doubleClick(pill index: Int, in window: NSWindow) throws {
        let point = try pillCentre(index, in: window)
        try click(at: point, count: 1, in: window)
        try click(at: point, count: 2, in: window)
    }

    /// The rename field's editor, once it has the keyboard and SwiftUI's focus state has caught up (AppKit's first
    /// responder changes a run-loop turn before `@FocusState` does; a person never types that fast).
    private func fieldEditor(in window: NSWindow) async -> NSTextView? {
        _ = await Poll.until { window.firstResponder is NSTextView }
        try? await Task.sleep(for: SnapshotRenderer.settleTime) // Only a pause; a cancelled sleep changes nothing.
        return window.firstResponder as? NSTextView
    }

    private func close(_ strip: Strip) {
        strip.terminal.terminateAll()
        strip.window.close()
    }

    @Test func doubleClickShowsTheFieldWithTheNameSelectedAndReturnCommits() async throws {
        let strip = await strip()
        let second = strip.terminal.tabs[1]
        try doubleClick(pill: 1, in: strip.window)
        #expect(await Poll.until { strip.terminal.renamingTabID == second.id }, "the double-click opened the field")
        #expect(strip.terminal.selectedTabID == second.id)
        let editor = try #require(await fieldEditor(in: strip.window), "the field has the keyboard")
        #expect(editor.string == "b")
        #expect(editor.selectedRange() == NSRange(location: 0, length: (editor.string as NSString).length))
        editor.insertText("server", replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(await Poll.until { strip.terminal.renamingTabID == nil }, "Return closed the field")
        #expect(second.customName == "server")
        #expect(strip.terminal.tabs.count == 2) // Not closed by the double-click.
        close(strip)
    }

    @Test func escapeCancels() async throws {
        let strip = await strip()
        let first = strip.terminal.tabs[0]
        try doubleClick(pill: 0, in: strip.window)
        let editor = try #require(await fieldEditor(in: strip.window), "the field has the keyboard")
        editor.insertText("draft", replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(await Poll.until { strip.terminal.renamingTabID == nil }, "Escape closed the field")
        #expect(first.customName == nil)
        #expect(first.displayTitle == "a")
        close(strip)
    }

    /// Rename Tab… from the context menu (the view model's `beginRename`, no click on the pill): the field takes the
    /// keyboard as it appears, with the name selected (run 48535178717 t05: it never had the keyboard).
    @Test func renameFromTheMenuGivesTheFieldTheKeyboard() async throws {
        let strip = await strip()
        let first = strip.terminal.tabs[0]
        strip.terminal.beginRename(id: first.id)
        let editor = try #require(await fieldEditor(in: strip.window), "the field has the keyboard")
        #expect(strip.terminal.renamingTabID == first.id)
        #expect(editor.string == "a")
        #expect(editor.selectedRange() == NSRange(location: 0, length: (editor.string as NSString).length))
        editor.insertText("kitetabone", replacementRange: editor.selectedRange())
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(await Poll.until { strip.terminal.renamingTabID == nil }, "Return closed the field")
        #expect(first.customName == "kitetabone")
        close(strip)
    }

    /// A click elsewhere takes the keyboard from the field (here: an AppKit text view becomes first responder, as the
    /// terminal view does on a click in the terminal): the typed name is committed.
    @Test func losingTheKeyboardCommits() async throws {
        let terminalStandIn = NSTextView(frame: .zero)
        let strip = await strip(standIn: terminalStandIn)
        let first = strip.terminal.tabs[0]
        try doubleClick(pill: 0, in: strip.window)
        let editor = try #require(await fieldEditor(in: strip.window), "the field has the keyboard")
        editor.insertText("logs", replacementRange: editor.selectedRange())
        #expect(strip.window.makeFirstResponder(terminalStandIn))
        #expect(await Poll.until { strip.terminal.renamingTabID == nil }, "the focus loss closed the field")
        #expect(first.customName == "logs")
        close(strip)
    }
}
