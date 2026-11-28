import Foundation

/// What the harness reads of the copy's open panel before it sends ⇧⌘G (rows L, L2.sfo.panel): whether the panel is
/// the copy's focused window, and the role of the copy's focused element and whether that element is in the panel.
///
/// ROWL: on macOS 14+ `NSOpenPanel` is a shell window whose Open/Cancel buttons are its own, while the file browser
/// is a remote view served by `com.apple.appkit.xpc.openAndSavePanelService`. The "Open" button is in Accessibility
/// as soon as the shell exists; the browser, which takes ⇧⌘G, comes later. So "the panel has an Open button" does not
/// mean "the panel takes keys": the harness waits until the focus is in the panel's file browser.
public struct OpenPanelFocus: Sendable, Equatable {
    /// The roles of the file browser's views (list, column, icon and sidebar views) that take ⇧⌘G.
    public static let browserRoles: Set<String> = ["AXList", "AXOutline", "AXBrowser", "AXTable"]

    public let panelIsFocusedWindow: Bool
    /// The role of the copy's focused element (`AXFocusedUIElement`), `nil` when it has none.
    public let focusedRole: String?
    /// Whether the focused element's window (`AXWindow`) is the panel.
    public let focusIsInPanel: Bool

    public init(panelIsFocusedWindow: Bool, focusedRole: String?, focusIsInPanel: Bool) {
        self.panelIsFocusedWindow = panelIsFocusedWindow
        self.focusedRole = focusedRole
        self.focusIsInPanel = focusIsInPanel
    }

    /// The panel is the copy's focused window and its file browser has the keyboard focus.
    public var takesKeys: Bool {
        panelIsFocusedWindow && focusIsInPanel && Self.browserRoles.contains(focusedRole ?? "")
    }

    /// For the log and the failure message.
    public var summary: String {
        "panel focused window: \(panelIsFocusedWindow ? "yes" : "no"); focused: \(focusedRole ?? "nothing")"
            + " (\(focusIsInPanel ? "in the panel" : "not in the panel"))"
    }
}
