import AppKit

/// ⌘` / ⇧⌘` by physical key (CMDBACKTICK): a local key-down monitor that matches the grave key's key code
/// (`ProjectCycleDirection`), so Next / Previous Project work on every layout and input method, before any view (the
/// terminal, the editor, the chat's text field) or the system's window cycling sees the key.
///
/// The second app-wide event monitor next to double-⇧ (ADR 0034, amended by
/// `docs/decisions/2026-12/2026-12-04-cmd-backtick-projects.md`). It consumes only a ⌘` / ⇧⌘` that switched projects;
/// every other event, and a ⌘` that could not switch (one project, no project window key, a sheet or modal up), passes
/// on unchanged, so the Window menu item or the system handles it as before.
@MainActor
final class ProjectCycleKeyMonitor {
    private let installer: any EventMonitorInstalling
    /// Steps one project in the direction from the key project window; `true` when it switched.
    private let cycle: @MainActor (ProjectCycleDirection) -> Bool
    /// The keymap in force (Settings → Keymap), read at each key: the keys follow the user's Next / Previous Project
    /// bindings, and an unbound direction is not handled (audit 0.1.10 D5).
    private let keymap: @MainActor () -> Keymap
    private var token: Any?

    init(
        installer: any EventMonitorInstalling,
        keymap: @escaping @MainActor () -> Keymap,
        cycle: @escaping @MainActor (ProjectCycleDirection) -> Bool
    ) {
        self.installer = installer
        self.keymap = keymap
        self.cycle = cycle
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
            let (keyCode, flags) = (event.keyCode, event.modifierFlags)
            let consumed = event.type == .keyDown && MainActor.assumeIsolated {
                guard let self, let direction = ProjectCycleDirection(
                    keyCode: keyCode, modifiers: flags, keymap: self.keymap()
                ) else {
                    return false
                }
                return self.cycle(direction)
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
}
