@testable import Kite
import SwiftUI

/// A `MenuBarStatusItemHosting` that records what the controller asks for; `click()` and `dismiss()` play a click on
/// the item and a close the host makes itself (Esc, a click outside).
@MainActor
final class FakeMenuBarStatusItemHost: MenuBarStatusItemHosting {
    private(set) var isItemInstalled = false
    private(set) var isPanelShown = false
    private(set) var content: MenuBarStatusItemContent?
    private(set) var image: ImageAssetName?
    private(set) var accessibilityLabel: String?
    private(set) var installs = 0
    private(set) var panelShows = 0
    private(set) var contentChanges = 0
    private var onClick: (@MainActor () -> Void)?
    private var onDismiss: (@MainActor () -> Void)?

    func installItem(onClick: @escaping @MainActor () -> Void) {
        self.onClick = onClick
        if !isItemInstalled {
            installs += 1
        }
        isItemInstalled = true
    }

    func removeItem() {
        closePanel()
        isItemInstalled = false
        image = nil
    }

    func show(_ content: MenuBarStatusItemContent) {
        self.content = content
        image = content.image
        accessibilityLabel = content.accessibilityLabel
    }

    func showPanel(_: AnyView, onDismiss: @escaping @MainActor () -> Void) {
        isPanelShown = true
        panelShows += 1
        self.onDismiss = onDismiss
    }

    func closePanel() {
        isPanelShown = false
        onDismiss = nil
    }

    func panelContentDidChange() {
        contentChanges += 1
    }

    func click() {
        onClick?()
    }

    func dismiss() {
        let onDismiss = onDismiss
        closePanel()
        onDismiss?()
    }
}
