import AppKit
import SwiftUI

/// The window of the menu bar's AI sessions panel (step 51): borderless and **non-activating**, so it takes the
/// keyboard (Esc closes it) without making Kite the active app: the app in front stays in front, keeps its menu bar,
/// and gets the keyboard back when the panel closes. A transient `NSPopover` cannot do both: without activating Kite
/// its window never gets the keyboard (no Esc) and a click in another app does not close it (ClickPanelPresenter's
/// note on popovers). Clear, with the window shadow; the SwiftUI content draws the card.
final class MenuBarSessionsPanel: NSPanel {
    /// The panel's identifier (tests find its window by it).
    static let panelIdentifier = NSUserInterfaceItemIdentifier("menuBar.sessions")

    /// Esc in the panel.
    var onCancel: (@MainActor () -> Void)?

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        identifier = Self.panelIdentifier
        isReleasedWhenClosed = false
        becomesKeyOnlyIfNeeded = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        animationBehavior = .utilityWindow
        hidesOnDeactivate = false
        collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary, .canJoinAllSpaces]
    }

    /// A borderless window cannot become key by default; this one must, for Esc.
    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        false
    }

    override func cancelOperation(_: Any?) {
        onCancel?()
    }

    /// Esc closes the panel whatever view holds the keyboard (a focused button does not pass it up as
    /// `cancelOperation`).
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, Self.isEscape(event) {
            onCancel?()
            return
        }
        super.sendEvent(event)
    }

    static func isEscape(_ event: NSEvent) -> Bool {
        event.charactersIgnoringModifiers == String(KeyEquivalent.escape.character)
            && event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty
    }
}
