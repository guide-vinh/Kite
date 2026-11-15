import AppKit
import SwiftUI

/// Shows a click-opened card (the editor's Get Info, UX1-11) in a borderless, non-activating child panel under its
/// anchor (the button): the panel can never become key, so the editor keeps the keyboard and its first responder while
/// the card shows, and no click is eaten. The 0db39ed rail hint pattern (`ProjectRailHintPresenter`), for content a
/// click opens: a local event monitor closes the card on a mouse-down anywhere but the card or its button and lets that
/// click go on (one click places the caret), and closes it on Esc (`ClickPanelEventRoute`); the button's own action
/// closes it when it is open. It also closes when its window stops being key. `onDismiss` hears every close the
/// presenter makes itself, so the button's state follows. An `NSPopover` (SwiftUI's `.popover`) instead took key, and
/// the next click outside it only closed it.
@MainActor
final class ClickPanelPresenter {
    /// The panel's identifier (tests find the card's window by it).
    static let panelIdentifier = NSUserInterfaceItemIdentifier("clickPanel.card")

    var onDismiss: (() -> Void)?
    private var panel: NSPanel?
    private var host: NSHostingView<AnyView>?
    private weak var anchor: NSView?
    private var monitor: Any?
    private var resignObserver: NSObjectProtocol?

    var isShown: Bool {
        panel?.isVisible ?? false
    }

    /// Shows `content` `gap` below `anchor`, centred on it and kept inside its window, or updates it when shown.
    func show(_ content: AnyView, below anchor: NSView, gap: CGFloat) {
        guard let window = anchor.window else {
            return
        }
        let panel = panel ?? makePanel()
        let host = host ?? NSHostingView(rootView: content)
        host.rootView = content
        panel.contentView = host
        panel.appearance = window.effectiveAppearance
        panel.setFrame(Self.frame(size: host.fittingSize, below: anchor, in: window, gap: gap), display: true)
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
            observeResignKey(of: window)
        }
        panel.orderFront(nil)
        self.panel = panel
        self.host = host
        self.anchor = anchor
        installMonitor()
    }

    func hide() {
        removeMonitor()
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
        resignObserver = nil
        guard let panel else {
            return
        }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    /// Under the anchor, centred on it, inside the window's frame horizontally (`gap` from its edges).
    private static func frame(size: NSSize, below anchor: NSView, in window: NSWindow, gap: CGFloat) -> NSRect {
        let button = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let bounds = window.frame
        let x = min(max(button.midX - size.width / 2, bounds.minX + gap), bounds.maxX - gap - size.width)
        return NSRect(origin: NSPoint(x: x, y: button.minY - gap - size.height), size: size)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        panel.identifier = Self.panelIdentifier
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary]
        return panel
    }

    private func installMonitor() {
        guard monitor == nil else {
            return
        }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        monitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self else {
                return event
            }
            return monitored(event)
        }
    }

    private func removeMonitor() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    private func monitored(_ event: NSEvent) -> NSEvent? {
        guard isShown else {
            return event
        }
        let route = ClickPanelEventRoute.route(
            for: kind(of: event), onCard: event.window === panel, onAnchor: isOnAnchor(event)
        )
        switch route {
        case .keeps:
            return event
        case .closesAndPassesOn:
            dismiss()
            return event
        case .closesAndConsumes:
            dismiss()
            return nil
        }
    }

    private func kind(of event: NSEvent) -> ClickPanelEventRoute.Event {
        guard event.type == .keyDown else {
            return .mouseDown
        }
        let isEscape = event.charactersIgnoringModifiers == String(KeyEquivalent.escape.character)
            && event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty
        guard isEscape, !TextInputComposition.isComposing(in: event.window?.firstResponder) else {
            return .otherKey
        }
        return .escape
    }

    private func isOnAnchor(_ event: NSEvent) -> Bool {
        guard let anchor, event.window === anchor.window else {
            return false
        }
        return anchor.bounds.contains(anchor.convert(event.locationInWindow, from: nil))
    }

    private func observeResignKey(of window: NSWindow) {
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.dismiss()
            }
        }
    }

    private func dismiss() {
        hide()
        onDismiss?()
    }
}
