import SwiftUI

/// The menu bar host under tests (step 51): no status item and no panel, so the hosted test app never adds an icon to
/// the developer's menu bar. As `InertLocalNotificationPoster`.
@MainActor
final class InertMenuBarStatusItemHost: MenuBarStatusItemHosting {
    var isItemInstalled: Bool {
        false
    }

    var isPanelShown: Bool {
        false
    }

    func installItem(onClick _: @escaping @MainActor () -> Void) {}

    func removeItem() {}

    func showIcon(_: ImageAssetName, accessibilityLabel _: String) {}

    func showPanel(_: AnyView, onDismiss _: @escaping @MainActor () -> Void) {}

    func closePanel() {}

    func panelContentDidChange() {}
}
