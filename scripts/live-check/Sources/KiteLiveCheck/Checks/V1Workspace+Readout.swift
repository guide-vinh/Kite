import ApplicationServices
import Foundation
import LiveCheckCore

/// What the "project shown" test saw when it gave up (LC2: V1.claude, V1.switch8, V1.restore and C, D, G, H, I, M,
/// N, O timed out on it although their screenshots show the project open): every window's role, identifier and
/// title, which one is focused, whether it holds the rail, and the rail's project tiles with their values. Read-only;
/// names and states only, never file or terminal contents.
extension V1Workspace {
    /// "windows: [AXWindow id=… "p1" rail focused]; rail buttons of the front window: p1 = current project, …".
    func shownReadout() -> String {
        let focused = app.element(kAXFocusedWindowAttribute)
        let windows: [String] = app.windows.map { describe($0, focused: focused) }
        let buttons: [String] = frontWindow.map { window in railButtons(in: window).map(describe) } ?? []
        let buttonText = buttons.isEmpty ? "none" : buttons.joined(separator: "; ")
        return "windows: [\(windows.joined(separator: "; "))]; rail buttons of the front window: \(buttonText)"
    }

    private func describe(_ window: AXElement, focused: AXElement?) -> String {
        let railMark = rail(in: window) == nil ? "no rail" : "rail"
        let focusMark = focused.map { CFEqual($0.raw, window.raw) } == true ? " focused" : ""
        let title = window.title ?? ""
        return "\(window.role ?? "?") id=\(window.identifier ?? "-") \"\(title)\" \(railMark)\(focusMark)"
    }

    private func describe(_ button: AXElement) -> String {
        let isTile = button.actionNames.contains { V1ActionName.matches($0, V1Labels.closeProjectAction) }
        return "\(button.label ?? "?")\(isTile ? "" : " (no tile)") = \(button.valueText ?? "-")"
    }

    /// Every button of the rail group (tiles and the others), else the tiles found in the window, for the readout.
    private func railButtons(in window: AXElement) -> [AXElement] {
        guard let rail = rail(in: window) else { return tiles(in: window) }
        return AXSearch.all(AXQuery(role: kAXButtonRole), under: rail)
    }

    /// The timeout of a "`name` shown" wait, with the readout and the windows' outline file (`WindowOutline`).
    func notShown(_ name: String, _ how: String) -> V1CheckError {
        let readout = shownReadout()
        let outline = WindowOutline(context: context).record(nil, reason: "\(name) shown \(how)")
        return .timedOut("\(name) shown \(how) (window title \(name), its tile \"\(V1Labels.currentProject)\"); saw "
            + "\(readout); \(outline)")
    }
}
