import AppKit
@testable import Kite
import Testing

/// The double-⇧ monitor (the app's one event monitor): installed once, removed on teardown, observe-only (every event
/// is returned unchanged), and — fed real `flagsChanged` events through the installed handler with a real terminal
/// view (SwiftTerm's, or Kite's `TerminalGridView`) first responder — it opens Search Everywhere (All) in the key
/// project window and the shell gets no bytes; not while a sheet is attached, a modal runs or the key window is not a
/// project window.
@MainActor
struct DoubleShiftMonitorTests {
    /// A workspace whose window is a hosted terminal window, the opener over it and the monitor on a fake installer.
    @MainActor
    private struct Harness {
        let terminal: HostedEngineTerminal
        let workspace = WorkspaceFixture().makeWorkspace(project: URL(
            filePath: "/project",
            directoryHint: .isDirectory
        ))
        let installer = FakeEventMonitorInstaller()
        let monitor: DoubleShiftMonitor

        init(
            engine: TerminalEngineChoice = .swiftTerm, keyWindow: NSWindow? = nil, modalWindow: NSWindow? = nil
        ) throws {
            terminal = try HostedEngineTerminal(engine: engine)
            let window = terminal.window
            workspace.hostsWindow = { $0 == ObjectIdentifier(window) }
            let workspaces = [workspace]
            let opener = SearchEverywhereOpener(
                workspaces: { workspaces }, keyWindow: { keyWindow ?? window }, modalWindow: { modalWindow }
            )
            monitor = DoubleShiftMonitor(
                installer: installer,
                detector: DoubleShiftDetector(
                    interval: Timing.doubleShiftInterval, now: { ProcessInfo.processInfo.systemUptime }
                ),
                onDoubleShift: { opener.open() }
            )
            monitor.install()
        }

        /// Shift down, up, down, up through the installed handler, each returned event then delivered to the window
        /// as AppKit would (`NSWindow.sendEvent`, to the terminal view).
        func doubleShift() throws {
            let handler = try #require(installer.handler)
            for down in [true, false, true, false] {
                let event = try ModifierKeyEvent.shift(down: down)
                let delivered = try #require(handler(event))
                #expect(delivered === event, "observe only: the event is not changed or swallowed")
                terminal.window.sendEvent(delivered)
            }
        }
    }

    @Test func installsOnceForFlagsChangedAndKeyDownAndRemoves() {
        let installer = FakeEventMonitorInstaller()
        let monitor = DoubleShiftMonitor(
            installer: installer,
            detector: DoubleShiftDetector(interval: Timing.doubleShiftInterval, now: { 0 }),
            onDoubleShift: {}
        )
        #expect(!monitor.isInstalled)
        monitor.install()
        monitor.install()
        #expect(installer.installCount == 1)
        #expect(installer.mask == [.flagsChanged, .keyDown])
        #expect(monitor.isInstalled)
        monitor.remove()
        monitor.remove()
        #expect(installer.removeCount == 1)
        #expect(!monitor.isInstalled)
    }

    @Test func aKeyDownIsReturnedUnchanged() throws {
        let harness = try Harness()
        defer { harness.terminal.window.close() }
        let handler = try #require(harness.installer.handler)
        let key = try RealKeyEvent.keyDown(for: Shortcut(key: "a", modifiers: []))
        #expect(handler(key) === key)
        #expect(!harness.workspace.searchEverywhere.isPresented)
    }

    /// With either engine's terminal view focused (Kite's `TerminalGridView` too): the monitor only observes.
    @Test(arguments: TerminalEngineChoice.allCases)
    func doubleShiftWithTerminalFocusOpensAllAndSendsNoBytes(engine: TerminalEngineChoice) throws {
        let harness = try Harness(engine: engine)
        defer { harness.terminal.window.close() }
        #expect(harness.terminal.window.firstResponder === harness.terminal.view)
        try harness.doubleShift()
        #expect(harness.workspace.searchEverywhere.isPresented)
        #expect(harness.workspace.searchEverywhere.tab == .all)
        #expect(harness.terminal.sentBytes.isEmpty, "\(engine) bytes: \(harness.terminal.sentBytes)")
    }

    @Test func notWhileASheetIsAttached() async throws {
        let harness = try Harness()
        defer { harness.terminal.window.close() }
        let sheet = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        sheet.isReleasedWhenClosed = false
        harness.terminal.window.beginSheet(sheet, completionHandler: nil)
        #expect(await Poll.until { harness.terminal.window.attachedSheet === sheet })
        try harness.doubleShift()
        #expect(!harness.workspace.searchEverywhere.isPresented)
        harness.terminal.window.endSheet(sheet)
        #expect(await Poll.until { harness.terminal.window.attachedSheet == nil })
        try harness.doubleShift()
        #expect(harness.workspace.searchEverywhere.isPresented, "the same taps open it once the sheet is gone")
    }

    @Test func notWhileAModalRunsNorInANonProjectWindow() throws {
        let other = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        other.isReleasedWhenClosed = false
        defer { other.close() }
        let modal = try Harness(modalWindow: other)
        defer { modal.terminal.window.close() }
        try modal.doubleShift()
        #expect(!modal.workspace.searchEverywhere.isPresented)
        let welcome = try Harness(keyWindow: other)
        defer { welcome.terminal.window.close() }
        try welcome.doubleShift()
        #expect(!welcome.workspace.searchEverywhere.isPresented)
    }

    @Test func shiftWithCommandBetweenDoesNotOpen() throws {
        let harness = try Harness()
        defer { harness.terminal.window.close() }
        let handler = try #require(harness.installer.handler)
        let events = try [
            ModifierKeyEvent.shift(down: true),
            ModifierKeyEvent.command(flags: [.maskShift, .maskCommand]),
            ModifierKeyEvent.command(flags: .maskShift),
            ModifierKeyEvent.shift(down: false),
            ModifierKeyEvent.shift(down: true),
            ModifierKeyEvent.shift(down: false),
        ]
        for event in events {
            #expect(handler(event) === event)
        }
        #expect(!harness.workspace.searchEverywhere.isPresented)
    }

    /// Building the app's environment installs nothing; `KiteApp` installs its monitor once a window appears.
    @Test func theCompositionRootBuildsTheMonitorWithoutInstallingIt() {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        #expect(!environment.doubleShiftMonitor.isInstalled)
    }
}
