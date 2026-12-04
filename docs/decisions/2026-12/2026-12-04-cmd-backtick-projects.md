# ⌘` / ⇧⌘` go to the next / previous project in rail order, matched by physical key
- **Date:** 2026-12-04
- **Author:** Peer CMDBACKTICK (PO request 2026-12-04, PO full authority 2026-11-24 for the design calls); recorded by
  the Peer

- **Context:** The PO switches projects with ⌘` in other IDEs (JetBrains "Next Project Window", VS Code) and asked for
  the same in Kite: ⌘ plus the key left of "1" is the next project, ⇧⌘ on that key the previous one, also on
  non-US layouts and with Vietnamese input. Until now `ShortcutRegistry.reservedSystemShortcuts` kept ⌘` / ⇧⌘` for
  the system's window cycling. That cannot reach projects: a project window holds several projects through the rail
  (`ProjectWindowRouter`, "Open projects in: current window" is the default, `ProjectWindowCoordinator`), so most
  projects are not windows at all, and the system cycle also visits Welcome and Settings in z-order, not rail order.
- **Decision:**
  - New actions `ShortcutAction.nextProject` / `.previousProject`, ⌘` / ⇧⌘` in both presets
    (`ShortcutRegistry.nextProject`, `.previousProject`), context global; both keys leave the reserved list (⌘⇥ stays).
    Titles "Next Project" / "Previous Project", "Dự án tiếp theo" / "Dự án trước" (Settings table, also the keymap).
  - Window menu items Next Project / Previous Project right after Go to Project 9 (`ProjectRailCommands`). They step
    along `ProjectRailSource.openProjectURLs` (the rail order the tiles show) from the key window's project and wrap
    around (`ProjectCycleDirection.neighbor(of:in:)`), switching through `ProjectRailViewModel.switchTo`, so a project
    in the same window becomes active and one in another window comes forward at this window's frame, as a rail click.
    Disabled with fewer than two projects or outside a project window, so one project does nothing.
  - The key is matched by physical key code as well (`ProjectCycleKeyMonitor`, a local key-down monitor): key code 50
    (`kVK_ANSI_Grave`, the key the system's "Move focus to next window" binds) with exactly ⌘ or ⇧⌘ (Caps Lock and Fn
    ignored). A menu key equivalent matches the character, and the Vietnamese layout puts "₫" on that key, Shift gives
    "~", and dead-key layouts give other characters; the key code is the same on all of them. The monitor consumes the
    event only when it switched; otherwise (one project, Welcome or Settings key, a sheet or app-modal window up) the
    event goes on unchanged to the menu item and the system. It sees the key before any view, so the terminal, the
    editor and the chat's text field never get it; the terminal also drops every ⌘ key itself
    (`TerminalProjectKeyEquivalentTests`). This amends ADR 0034's "no other event monitor exists in the app": there are
    now two, both installed by `KiteApp` from the first window and removed in `applicationWillTerminate`.
- **Alternatives considered:**
  - Keep ⌘` as the system's window cycling and only make it reliable: rejected, it cannot reach projects that share a
    window, and its order is the window stack, not the rail.
  - Menu key equivalent only: rejected, it misses layouts whose grave key types another character (Vietnamese "₫").
  - A global monitor or event tap: rejected, needs Accessibility permission and sees other apps' keys.
- **Consequences:** On ISO keyboards the key left of "1" is `kVK_ISO_Section` (10, "§"), not the grave key; there ⌘`
  is the key beside left Shift, the same key the system's window cycling uses, and ⌘§ does nothing. Kite no longer
  cycles its own windows with ⌘` while a project window is key and more than one project is open (Window menu and the
  rail still reach Welcome and Settings).
