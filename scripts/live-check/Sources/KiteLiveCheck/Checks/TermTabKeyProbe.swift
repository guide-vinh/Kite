import Foundation
import LiveCheckCore

/// MAXFS run 1: in full screen the hook's ⌃⌘T did nothing. TT.fsrestore tells the routes apart while the window is in
/// full screen: the menu item's state and the window's key / main state first, then ⌃⌘T as a real key (what a person
/// presses; required), then the copy's hook route in background mode (`LiveCheckHook`, whose reply names who took the
/// key and the key window), and, when the real key did nothing, an Accessibility press of the File menu's item. Each
/// route's outcome is a note in the verdict. Hosted run 47501737372: the real ⌃⌘T works in full screen, so MAXFS
/// run 1's failure was the hook's key delivery, not Kite.
@MainActor
struct TermTabKeyProbe {
    let driver: TermTabDriver

    private var menuPath: [String] {
        [Self.fileMenu, TermTabLabels.showAsTabsButton]
    }

    private static let fileMenu = "File"
    private static let moveKey = KeyStroke(.t, [.control, .command])

    /// Moves the terminal into the editor strip with a real ⌃⌘T while in full screen; `true` once it is there.
    func moveUpInFullScreen(_ verdict: inout TerminalVerdict) async throws -> Bool {
        verdict.note("before ⌃⌘T in full screen: \(state())")
        try await driver.pressMove()
        let up = try await driver.waitForPlacement(top: 1, panel: 0)
        verdict.note("real ⌃⌘T: \(driver.placement())")
        if !up {
            try await pressMenuItem(&verdict)
        }
        verdict.require(up, "in full screen, a real ⌃⌘T shows the terminal as an editor tab", seen: driver.placement())
        guard up else { return false }
        try await hookRoute(&verdict)
        return try await driver.waitForPlacement(top: 1, panel: 0)
    }

    /// The hook's ⌃⌘T (it moves the terminal back to the panel when it works); then a real ⌃⌘T up again. Only in
    /// background mode: a classic run launches the copy without its hook (hosted run 47501737372).
    private func hookRoute(_ verdict: inout TerminalVerdict) async throws {
        guard driver.context.gate.mode == .background else {
            verdict.note("hook ⌃⌘T: not tried (classic mode, the copy has no hook)")
            return
        }
        let reply: String
        do {
            try await driver.context.gate.sendThroughHook(Self.moveKey)
            reply = "done"
        } catch {
            reply = "not done (\(error.localizedDescription))"
        }
        let down = try await driver.waitForPlacement(top: 0, panel: 1)
        verdict.note("hook ⌃⌘T in full screen: \(reply); \(down ? "moved to the panel" : "nothing moved"), "
            + "\(driver.placement()); see the run log's hook line for who took the key")
        if down {
            try await driver.pressMove()
        }
    }

    /// The File menu's item pressed by Accessibility (a menu click), when the real key did nothing.
    private func pressMenuItem(_ verdict: inout TerminalVerdict) async throws {
        do {
            try driver.context.gate.pressMenuItem(menuPath)
            let up = try await driver.waitForPlacement(top: 1, panel: 0)
            verdict.note("File menu item by Accessibility: \(up ? "moved" : "nothing moved"), \(driver.placement())")
        } catch {
            verdict.note("File menu item by Accessibility: \(error.localizedDescription)")
        }
    }

    /// The menu item's enabled state and the window's main / focused state (Accessibility).
    private func state() -> String {
        let app = driver.workspace.app
        let item = EditorAX.menuItem(menuPath, in: app)
        let enabled = item.map { $0.isEnabled.map(String.init) ?? "?" } ?? "no item"
        let window = driver.workspace.frontWindow
        let main = window?.bool("AXMain").map(String.init) ?? "?"
        let focused = window?.bool("AXFocused").map(String.init) ?? "?"
        return "menu item \"\(TermTabLabels.showAsTabsButton)\" enabled \(enabled), window main \(main), "
            + "focused \(focused), full screen \(window.map(TerminalAX.isFullScreen) ?? false)"
    }
}
