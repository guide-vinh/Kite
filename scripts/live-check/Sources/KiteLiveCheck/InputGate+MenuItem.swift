import ApplicationServices
import LiveCheckCore

/// Menu items of the copy's menu bar, pressed through `press` (moved out of InputGate.swift to keep it short).
extension InputGate {
    /// Presses the menu item at a title path of the copy's menu bar, e.g. `["File", "New AI Session"]`.
    func pressMenuItem(_ path: [String]) throws {
        guard let item = AXSearch.menuItem(path: path, in: .application(pid: pid)) else {
            throw InputGateError.menuItemNotFound(path)
        }
        if mode == .background, item.isEnabled == false {
            // SwiftUI's items act on the key window's focused values; an inactive app has none (LIVEFREE).
            let reason = BackgroundInput.disabledMenuItemReason(path)
            console.line("input refused: \(reason)")
            throw InputGateError.needsIdle(reason)
        }
        try press(item)
    }
}
