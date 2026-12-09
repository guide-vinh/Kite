import AppKit

/// ⌘W closes the focused tab before the menu sees the key (FIXBASICS3, BASICS2 bug 1): a local key-down monitor for
/// the keymap's Close Tab key that closes the terminal or editor tab `CloseCommandRouter` picks.
///
/// Why: on macOS 27 the system File > Close keeps ⌘W and SwiftUI's routed Close Tab item can come up without its key
/// (measured in the hosted app, run 48245406813 row basics2/r01-cmdw: Close Tab without a key, Close ⌘W), so ⌘W
/// closed the whole window from an editor. The third app-wide monitor next to double-⇧ and ⌘`
/// (`docs/decisions/2026-12/2026-12-09-close-key-monitor.md`). It consumes only a key that closed a tab; a key whose
/// route is the window (or nothing) passes on unchanged, so the menu's Close closes the window as before.
@MainActor
final class CloseKeyMonitor {
    private let installer: any EventMonitorInstalling
    /// The keymap in force (Settings → Keymap), read at each key.
    private let keymap: @MainActor () -> Keymap
    /// The terminal and workspace of the key window, or `nil` when it is no project window or a sheet is up.
    private let target: @MainActor () -> CloseTarget?
    private var token: Any?

    init(
        installer: any EventMonitorInstalling,
        keymap: @escaping @MainActor () -> Keymap,
        target: @escaping @MainActor () -> CloseTarget?
    ) {
        self.installer = installer
        self.keymap = keymap
        self.target = target
    }

    var isInstalled: Bool {
        token != nil
    }

    /// Installs the monitor (once; a second call does nothing).
    func install() {
        guard token == nil else {
            return
        }
        token = installer.addLocalMonitor(matching: .keyDown) { [weak self] event in
            // AppKit runs local monitors on the main thread; only the verdict (a `Bool`) leaves the isolation.
            let (characters, flags) = (event.charactersIgnoringModifiers, event.modifierFlags)
            let consumed = event.type == .keyDown && MainActor.assumeIsolated {
                self?.handle(characters: characters, flags: flags) ?? false
            }
            return consumed ? nil : event
        }
    }

    func remove() {
        guard let token else {
            return
        }
        installer.removeMonitor(token)
        self.token = nil
    }

    /// Closes a tab when the key is the Close Tab key and the route is a tab; `true` when it did.
    func handle(characters: String?, flags: NSEvent.ModifierFlags) -> Bool {
        guard let shortcut = keymap().shortcut(for: .closeTerminalTab),
              Self.matches(shortcut, characters: characters, flags: flags),
              let target = target()
        else {
            return false
        }
        let route = target.route
        guard route.closesTab else {
            return false
        }
        target.perform(route)
        return true
    }

    /// Whether a key-down with `characters` (ignoring modifiers) and `flags` is `shortcut` (as `ShortcutKeyCatcher`).
    static func matches(_ shortcut: Shortcut, characters: String?, flags: NSEvent.ModifierFlags) -> Bool {
        let pressed = flags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .numericPad])
        return pressed == shortcut.modifierFlags && characters?.lowercased() == shortcut.menuKeyEquivalent
    }
}
