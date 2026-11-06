import AppKit
import SwiftUI

/// A key equivalent one view acts on while `isActive`, and nowhere else. A window offers key equivalents to its views
/// before the main menu (see `SelectAllKeyCatcher`), so a key can belong to a focused view without being a menu item,
/// which would take it from every other view. While inactive it declines and the key goes on as usual.
struct ShortcutKeyCatcher: NSViewRepresentable {
    /// `nil`: the action has no key in this keymap.
    let shortcut: Shortcut?
    let isActive: Bool
    let action: @MainActor () -> Void

    func makeNSView(context _: Context) -> CatcherView {
        let view = CatcherView()
        configure(view)
        return view
    }

    func updateNSView(_ view: CatcherView, context _: Context) {
        configure(view)
    }

    private func configure(_ view: CatcherView) {
        view.shortcut = shortcut
        view.isActive = isActive
        view.action = action
    }

    final class CatcherView: NSView {
        var shortcut: Shortcut?
        var isActive = false
        var action: (@MainActor () -> Void)?

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([
                .capsLock,
                .numericPad,
            ])
            guard isActive, let shortcut, flags == shortcut.modifierFlags,
                  event.charactersIgnoringModifiers?.lowercased() == shortcut.menuKeyEquivalent
            else {
                return false
            }
            action?()
            return true
        }
    }
}
