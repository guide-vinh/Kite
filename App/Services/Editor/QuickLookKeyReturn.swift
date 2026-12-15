import AppKit

/// Gives the keyboard back to the window that had it when the Quick Look panel opened (TREEQL Q07). The presenter
/// makes the panel key (`makeKeyAndOrderFront`); when the panel then closes itself (Esc, its close button, ⌘W in the
/// panel) AppKit can leave the app with no key window, and the first click in the project window only makes that
/// window key: the click is eaten. After the panel resigns key, and only when it is gone, the app is active and no
/// other window took the key, the source window becomes key again with the responder it had (the tree).
@MainActor
final class QuickLookKeyReturn {
    private weak var source: NSWindow?
    private weak var sourceResponder: NSResponder?

    /// The state the decision reads, so it can be tested without windows.
    struct State: Equatable {
        var panelVisible: Bool
        var appActive: Bool
        var hasKeyWindow: Bool
        var sourceCanTakeKey: Bool
    }

    /// Whether the source window gets the key back: the panel is gone, the app is active (a switch to another app is
    /// the user's), no other window is key (a click into another window is the user's) and the source can take it.
    static func shouldReturn(_ state: State) -> Bool {
        !state.panelVisible && state.appActive && !state.hasKeyWindow && state.sourceCanTakeKey
    }

    /// The panel is about to become key while `keyWindow` has the keyboard; a key window that is the panel itself
    /// (the panel following the tree's selection) keeps the source remembered before.
    func remember(keyWindow: NSWindow?, panel: NSWindow) {
        guard let keyWindow, keyWindow !== panel else {
            return
        }
        source = keyWindow
        sourceResponder = keyWindow.firstResponder
    }

    /// The panel resigned key; AppKit picks its next key window in the same turn, so the decision waits one turn.
    func panelResignedKey(panel: NSWindow) {
        Task { @MainActor [weak self, weak panel] in
            self?.returnKey(panelVisible: panel?.isVisible ?? false)
        }
    }

    private func returnKey(panelVisible: Bool) {
        guard let window = source else {
            return
        }
        let state = State(
            panelVisible: panelVisible,
            appActive: NSApp.isActive,
            hasKeyWindow: NSApp.keyWindow != nil,
            sourceCanTakeKey: window.isVisible && !window.isMiniaturized && window.canBecomeKey
        )
        if !panelVisible {
            source = nil // The panel is gone: a later resign (the panel shown again) remembers afresh.
        }
        guard Self.shouldReturn(state) else {
            return
        }
        window.makeKey()
        if let view = sourceResponder as? NSView, view.window === window, window.firstResponder !== view {
            window.makeFirstResponder(view)
        }
    }
}
