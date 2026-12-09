import AppKit
import SwiftUI

/// Shows a click-opened card (the editor's Get Info, UX1-11) in a borderless, non-activating child panel under its
/// anchor (the button): the panel can never become key, so the editor keeps the keyboard and its first responder while
/// the card shows, and no click is eaten. The 0db39ed rail hint pattern (`ProjectRailHintPresenter`), for content a
/// click opens: a local event monitor closes the card on a mouse-down anywhere but the card or its button and lets that
/// click go on (one click places the caret), and closes it on Esc in its own window (`ClickPanelEventRoute`); the
/// button's own action closes it when it is open. It also closes when its window stops being key, when the window's
/// keyboard moves to another view (a card opening takes it for its field, so the card's Esc is the card's, review A
/// M3), and when its anchor is hidden (`close()`). `onDismiss` hears every close the presenter makes itself, so the
/// button's state follows. An `NSPopover` (SwiftUI's `.popover`) instead took key, and the next click outside it only
/// closed it.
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
    private var responderObservation: NSKeyValueObservation?
    /// The window's first responder when the card opened.
    private weak var openingResponder: NSResponder?

    var isShown: Bool {
        panel?.isVisible ?? false
    }

    /// Shows `content` `gap` below `anchor`, centred on it and kept inside its window, or updates it when shown. An
    /// update replaces the content and moves the panel only when its frame changed, without a synchronous redraw
    /// (review A m3).
    func show(_ content: AnyView, below anchor: NSView, gap: CGFloat) {
        guard let window = anchor.window else {
            return
        }
        let wasShown = isShown
        let panel = panel ?? makePanel()
        let host = host ?? makeHost(content, in: panel)
        host.rootView = content
        panel.appearance = window.effectiveAppearance
        let frame = Self.frame(size: host.fittingSize, below: anchor, in: window, gap: gap)
        if panel.frame != frame {
            panel.setFrame(frame, display: false)
        }
        if panel.parent !== window {
            panel.parent?.removeChildWindow(panel)
            window.addChildWindow(panel, ordered: .above)
            observeResignKey(of: window)
        }
        self.panel = panel
        self.host = host
        self.anchor = anchor
        guard !wasShown else {
            return
        }
        panel.orderFront(nil)
        installMonitor()
        observeFirstResponder(of: window)
    }

    func hide() {
        removeMonitor()
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
        resignObserver = nil
        responderObservation = nil
        guard let panel else {
            return
        }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }

    /// Closes the card from outside the panel's own events (its anchor was hidden, the keyboard moved): at once, and
    /// `onDismiss` after the current view update (both happen from inside one).
    func close() {
        guard isShown else {
            return
        }
        hide()
        Task { @MainActor [weak self] in
            self?.onDismiss?()
        }
    }

    /// Under the anchor, centred on it, inside the window's frame horizontally (`gap` from its edges).
    private static func frame(size: NSSize, below anchor: NSView, in window: NSWindow, gap: CGFloat) -> NSRect {
        let button = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let bounds = window.frame
        let x = min(max(button.midX - size.width / 2, bounds.minX + gap), bounds.maxX - gap - size.width)
        return NSRect(origin: NSPoint(x: x, y: button.minY - gap - size.height), size: size)
    }

    private func makeHost(_ content: AnyView, in panel: NSPanel) -> NSHostingView<AnyView> {
        let host = NSHostingView(rootView: content)
        panel.contentView = host
        return host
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
        let inWindow = event.window != nil && (event.window === anchor?.window || event.window === panel)
        let route = ClickPanelEventRoute.route(
            for: kind(of: event), onCard: event.window === panel, onAnchor: isOnAnchor(event), inWindow: inWindow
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

    /// Closes the card once the window's keyboard moves to another responder than the one it had when the card
    /// opened: a card's field taking it (Quick Open, Go to Line, ...), a tool window key, a project switch.
    private func observeFirstResponder(of window: NSWindow) {
        openingResponder = window.firstResponder
        responderObservation = window.observe(\.firstResponder, options: [.new]) { [weak self] window, _ in
            MainActor.assumeIsolated {
                self?.firstResponderChanged(in: window)
            }
        }
    }

    private func firstResponderChanged(in window: NSWindow) {
        guard window.firstResponder !== openingResponder else {
            return
        }
        // A project switch drops the responder from inside a view update (`ProjectSlotHost`): `onDismiss` writes
        // SwiftUI state, so it waits until after the update (review C m1).
        close()
    }

    private func dismiss() {
        hide()
        onDismiss?()
    }
}
