import AppKit
import SwiftUI

/// ⌘A while the Changes list has focus: the section, not every row. The Edit menu's Select All would reach the list's
/// table view first (`onKeyPress` never sees a menu key equivalent), but a window offers key equivalents to its views
/// before the main menu, so this view takes the key there. While the list has no focus it declines and ⌘A goes on as
/// usual.
struct SelectAllKeyCatcher: NSViewRepresentable {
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
        view.isActive = isActive
        view.action = action
    }

    final class CatcherView: NSView {
        var isActive = false
        var action: (@MainActor () -> Void)?

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            let shortcut = ShortcutRegistry.selectAll
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([
                .capsLock,
                .numericPad,
            ])
            guard isActive, flags == shortcut.modifierFlags,
                  event.charactersIgnoringModifiers?.lowercased() == shortcut.menuKeyEquivalent
            else {
                return false
            }
            action?()
            return true
        }
    }
}
