import SwiftUI

/// What `MenuBarStatusItemController` drives in AppKit (step 51): the menu bar's status item and the panel a click on
/// it opens. `AppKitMenuBarStatusItemHost` in the app, `InertMenuBarStatusItemHost` under tests, a fake in unit tests.
@MainActor
protocol MenuBarStatusItemHosting: AnyObject {
    /// The status item is in the menu bar.
    var isItemInstalled: Bool { get }
    /// The panel shows.
    var isPanelShown: Bool { get }

    /// Puts the status item in the menu bar (nothing when it is there); `onClick` hears each click on it.
    func installItem(onClick: @escaping @MainActor () -> Void)
    /// Takes the status item out of the menu bar (closing the panel first); nothing when it is not there.
    func removeItem()
    /// The item's picture (the icon, and the usage beside it) and its VoiceOver label.
    func show(_ content: MenuBarStatusItemContent)
    /// Opens the panel under the item with `content`, without activating Kite. `onDismiss` hears a close the host
    /// makes itself (Esc, a click outside), not one asked for with `closePanel()`.
    func showPanel(_ content: AnyView, onDismiss: @escaping @MainActor () -> Void)
    /// Closes the panel; nothing when it is closed.
    func closePanel()
    /// The panel's content changed (rows came or went): its size follows, its top edge stays under the item.
    func panelContentDidChange()
}
