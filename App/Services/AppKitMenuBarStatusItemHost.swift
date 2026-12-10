import AppKit
import os
import SwiftUI

/// The menu bar's status item and its AI sessions panel in AppKit (step 51). The item is an `NSStatusItem` with a
/// template image (it follows the menu bar's tint, light and dark): square with the icon alone, as wide as its picture
/// with the usage beside it (`MenuBarStatusItemImage`). The panel is a `MenuBarSessionsPanel`
/// (non-activating): showing it makes it key without activating Kite, so the front app keeps its place and gets the
/// keyboard back on close. It closes on Esc (the panel), on a click in another app (a global mouse-down monitor; no
/// permission needed for mouse events) and when it stops being key (a click in one of Kite's windows); a click on the
/// item itself is left to the item's own action, which toggles. The SwiftUI content is dropped on close, so nothing of
/// it lives on while the panel is closed.
@MainActor
final class AppKitMenuBarStatusItemHost: NSObject, MenuBarStatusItemHosting {
    private let logger: Logger
    private var item: NSStatusItem?
    /// What the item shows now: drawn again only when it changes.
    private var content: MenuBarStatusItemContent?
    private var onClick: (@MainActor () -> Void)?
    private var panel: MenuBarSessionsPanel?
    private var hostingView: MenuBarSessionsHostingView?
    private var onDismiss: (@MainActor () -> Void)?
    private var mouseMonitor: Any?
    private var resignObserver: NSObjectProtocol?

    init(logger: Logger) {
        self.logger = logger
    }

    var isItemInstalled: Bool {
        item != nil
    }

    var isPanelShown: Bool {
        panel?.isVisible ?? false
    }

    func installItem(onClick: @escaping @MainActor () -> Void) {
        self.onClick = onClick
        guard item == nil else {
            return
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(itemClicked)
        self.item = item
    }

    func removeItem() {
        closePanel()
        if let item {
            NSStatusBar.system.removeStatusItem(item)
        }
        item = nil
        content = nil
    }

    func show(_ content: MenuBarStatusItemContent) {
        guard let item, let button = item.button, content != self.content else {
            return
        }
        self.content = content
        if let picture = MenuBarStatusItemImage.make(content) {
            button.image = picture
            item.length = content.segments.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
        } else {
            logger.error("Menu bar image \(content.image.rawValue, privacy: .public) is missing from the asset catalog")
        }
        button.setAccessibilityLabel(content.accessibilityLabel)
    }

    func showPanel(_ content: AnyView, onDismiss: @escaping @MainActor () -> Void) {
        guard item?.button?.window != nil, !isPanelShown else {
            return
        }
        let panel = panel ?? makePanel()
        let host = MenuBarSessionsHostingView(rootView: content)
        panel.contentView = host
        self.panel = panel
        hostingView = host
        self.onDismiss = onDismiss
        fit()
        panel.makeKeyAndOrderFront(nil)
        installDismissal(of: panel)
    }

    func closePanel() {
        removeDismissal()
        onDismiss = nil
        guard let panel else {
            return
        }
        panel.orderOut(nil)
        panel.contentView = nil
        hostingView = nil
    }

    func panelContentDidChange() {
        // After the current update: the content's new size is known then.
        Task { @MainActor [weak self] in
            self?.fit()
        }
    }

    // MARK: Private

    @objc private func itemClicked() {
        onClick?()
    }

    private func makePanel() -> MenuBarSessionsPanel {
        let panel = MenuBarSessionsPanel()
        panel.onCancel = { [weak self] in
            self?.dismiss()
        }
        return panel
    }

    /// Sizes the panel to its content and puts it under the item, inside the item's screen.
    private func fit() {
        guard let panel, panel.contentView != nil, let host = hostingView, let anchor = itemFrame else {
            return
        }
        let screen = (item?.button?.window?.screen ?? NSScreen.main)?.frame ?? anchor
        let frame = MenuBarPanelPlacement.frame(size: host.fittingSize, below: anchor, screen: screen)
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
            panel.invalidateShadow()
        }
    }

    /// The status item's place on the screen.
    private var itemFrame: CGRect? {
        guard let button = item?.button, let window = button.window else {
            return nil
        }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    private func installDismissal(of panel: MenuBarSessionsPanel) {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.clickedElsewhere()
            }
        }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.panelResignedKey()
            }
        }
    }

    private func removeDismissal() {
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
        }
        mouseMonitor = nil
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
        resignObserver = nil
    }

    /// A mouse-down outside Kite's windows. The menu bar may draw the item in another process, so a click on the item
    /// is heard here too: it is left to the item's action, which toggles (closed here, it would open again).
    private func clickedElsewhere() {
        if !MenuBarPanelPlacement.isOnItem(NSEvent.mouseLocation, item: itemFrame) {
            dismiss()
        }
    }

    /// A click on the item takes the key away too: its action toggles, so that click is left to it.
    private func panelResignedKey() {
        if NSEvent.pressedMouseButtons != 0,
           MenuBarPanelPlacement.isOnItem(NSEvent.mouseLocation, item: itemFrame)
        {
            return
        }
        let event = NSApp.currentEvent
        let isMouseDown = event?.type == .leftMouseDown || event?.type == .rightMouseDown
        if isMouseDown, let itemWindow = item?.button?.window, event?.window === itemWindow {
            return
        }
        dismiss()
    }

    private func dismiss() {
        let onDismiss = onDismiss
        closePanel()
        onDismiss?()
    }
}
