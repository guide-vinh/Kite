import AppKit
import SwiftUI

/// The keymap's Rename key on the focused Files tree (`FileTreeRenameKey`), taken by an app-level local key monitor
/// before the window handles the event. Return sent on to the window never reached the list's `onKeyPress` (TREEQL
/// Q00), so a monitor, which sees the key first, starts the rename; the press then goes no further. While the tree has
/// no focus, in another window, or with a sheet open, the key goes on untouched.
struct FileTreeRenameKeyCatcher: NSViewRepresentable {
    let isActive: Bool
    let keymap: Keymap
    /// Starts the rename; `false` when there is nothing to rename (no selected row), and the key goes on.
    let rename: @MainActor () -> Bool

    func makeNSView(context _: Context) -> CatcherView {
        let view = CatcherView()
        configure(view)
        return view
    }

    func updateNSView(_ view: CatcherView, context _: Context) {
        configure(view)
    }

    private func configure(_ view: CatcherView) {
        view.isActive = isActive
        view.keymap = keymap
        view.rename = rename
    }

    final class CatcherView: NSView {
        var isActive = false
        var keymap: Keymap?
        var rename: (@MainActor () -> Bool)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window == nil {
                stopMonitor()
            } else {
                startMonitor()
            }
        }

        /// One key-down from the monitor; `true` when it started a rename (the event is then dropped).
        func handle(_ event: NSEvent) -> Bool {
            handle(
                characters: event.charactersIgnoringModifiers,
                modifierFlags: event.modifierFlags,
                eventWindow: event.window
            )
        }

        /// The key-down's parts (`internal` for tests, which feed keys without a monitor or a window server event).
        func handle(characters: String?, modifierFlags: NSEvent.ModifierFlags, eventWindow: NSWindow?) -> Bool {
            guard let window, let keymap else {
                return false
            }
            let context = FileTreeRenameKey.Context(
                isTreeFocused: isActive,
                isTreeWindow: eventWindow === window,
                hasSheet: window.attachedSheet != nil
            )
            let catches = FileTreeRenameKey.catches(
                characters: characters, modifierFlags: modifierFlags, keymap: keymap, context: context
            )
            return catches && (rename?() ?? false)
        }

        private func startMonitor() {
            guard monitor == nil else {
                return
            }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                let handled = MainActor.assumeIsolated {
                    self?.handle(event) ?? false
                }
                return handled ? nil : event
            }
        }

        private func stopMonitor() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
            monitor = nil
        }
    }
}
