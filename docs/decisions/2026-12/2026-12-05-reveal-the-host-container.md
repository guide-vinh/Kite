# Reveal the container that hosts an action's target, or route it to a shown one
- **Date:** 2026-12-05
- **Author:** Peer hiddenfix (Supervisor brief HIDDENFIX, CROSSMODE report 2026-12-05); recorded by Peer hiddenfix

- **Context:** the CROSSMODE audit (`docs/slp/reports/2026-12-05-crossmode.md`, "Hidden-container sweep") found one
  class of bug: an action lands in a container the current mode hides, so nothing visible happens or the layout is
  undone. F6 Maximize Terminal maximized the panel that Tabs layout hides (an empty window); F8 ⌃⌘C opened the Chat in
  a closed panel; F9 the error banner lived only in the editor area that Maximize Terminal hides; F11 an editor-area
  terminal under Maximize Terminal counted as "in view", so its bell was dropped; F12 opening a file un-maximized a
  maximized editor area (the sidebar came back); F13 a notification or sessions-board click forced the panel open and
  wrote `terminalVisible` app-wide in Tabs layout; F7 the terminals' notices in Tabs layout were drawn only over an
  active terminal (never with a file tab active, twice with two panes). Each was patched at its call site before, with
  its own idea of what "shown" means.
- **Decision:** one pure rule, `ContainerReveal` (App/Models), over a `ContainerLayout` (maximized pane, sidebar shown
  and segment, Terminal shown, Tabs layout) and the containers `WindowContainer` (`.editorArea`, `.terminalPanel`,
  `.sidebar(tab)`):
  - `isShown`: the editor area is hidden only by Maximize Terminal (the editor area's own maximize shows it); the
    panel never shows in Tabs layout, else it is hidden when closed or under the editor area's maximize; a sidebar
    segment is hidden by any maximize, a collapsed column or another segment.
  - `steps(toShow:)`: the fewest `ContainerRevealStep`s (restore the layout, show the panel, show a segment) that bring
    a container on screen; `nil` when the mode cannot show it (the panel in Tabs layout), and the caller routes to the
    container that can (`terminalHost`: an editor-area terminal, every terminal in Tabs layout, lives in the editor
    area).
  - Hosts for things that are not a terminal: `maximizeTarget` (Maximize Terminal maximizes the acting terminal's
    host), `messageHost` (the error banner: the editor area, else the panel shown alone, at its bottom so it never sits
    in the title row), `terminalNoticesHost` (Tabs layout: once, over the focused editor pane).
  Applied by `ToolWindowsViewModel.reveal(_:showsTerminalsAsTabs:)` and `WorkspaceViewModel.reveal(_:)`,
  `host(ofTerminal:)`, `isHostShown(ofTerminal:)`. Every file open (`select`, `openPermanently`, `openDiff`,
  `openSessionDiff`, Go to Line) reveals `.editorArea` instead of restoring any maximize; the router focuses the tab in
  its host (`focusTerminal`); ⌃⌘C on a hidden host reveals it and opens (never closes) the Chat
  (`TerminalChatViewModel.isHostShown` / `revealHost`); the bell reads `setEditorAreaShown` fed from
  `ToolWindowsViewModel.onMaximizedPaneChange`. Tests: `ContainerRevealTests` (pure), `HiddenContainerWorkspaceTests`,
  `TerminalNotificationRouterHostTests`, `ChatToggleHiddenHostTests`.
- **Behaviour chosen for F12 (ADR 2026-12-05 remember-editor-maximize):** a file opened while the editor area is
  maximized opens in it and the maximize stays (the strip keeps its Restore button, so the layout is one click away);
  the sidebar does not come back. Under Maximize Terminal a file still restores the layout (the editor area is hidden).
- **Alternatives considered:** a patch per call site (rejected: six notions of "shown" drifted apart, which is how the
  class arose); mounting every feature in every container (rejected: two copies of state-bearing views, and the double
  notices were already a symptom); un-maximizing on every action (rejected: F12 and F13 are exactly that bug).
- **Consequences:** a new "show X" entry point asks `ContainerReveal` for X's host instead of calling
  `restoreLayout` / `show(.terminal)` directly. Not changed here: the terminal image viewer and Chat images (imglink
  Peer, F4/F5); the commit failure card while Changes is not the shown segment (its state is kept and shows with
  Changes; revealing would undo a maximize mid-work); the maximized header's bell-jump button with the editor area
  maximized in a window without a rail (unconfirmed in the audit).
