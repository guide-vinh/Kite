# Live checks run while the person works: AX actions plus a Debug-only command channel in the copy
- **Date:** 2026-12-03
- **Author:** Peer LIVEFREE (plan 0.1.9 track C, Supervisor with PO full authority 2026-11-24); recorded by the Peer

- **Context:** the live-check harness (`scripts/live-check`) needs the KiteAgentCheck copy frontmost for every step,
  because its keys and clicks are CGEvents (posted to the copy's PID, but only a frontmost app has a key window to
  receive them). Live runs therefore waited for 20 s of input idle and stalled for long stretches on 2026-12-03 while
  the PO worked (LIVE018: TT.move NOT RUN after the copy lost focus 3 times). Every UI release waits on live checks.
- **Decision:** a third run mode, `kite-live-check run --mode background` (`make live-check MODE=background`):
  - nothing is activated and no event goes through the window server. `InputGate` skips its frontmost check and
    still only acts on the copy's own elements; Accessibility actions and values (AXPress, AXShowMenu, named actions,
    AXFocused, AXValue) run as they are, since they reach a background app without activating it (measured);
  - keys and typing go to a command channel inside the copy (`App/Services/LiveCheck/LiveCheckHook`): a local
    distributed notification `<copy bundle id>.liveCheck.command` carrying the copy's PID, answered with
    `.liveCheck.reply`. The app makes the `NSEvent` itself and sends it to its frontmost window
    (`NSWindow.sendEvent`), so typing reaches the terminal's real key path. A ⌘ key equivalent goes to the main menu
    while the app is active; while it is not, SwiftUI's menu items have no focused values (measured: ⌃⌘T matched the
    menu and did nothing), so `LiveCheckKeyActions` looks the stroke up in the current keymap and runs the same
    view-model call as the menu item for the few actions the background checks use (⌃⌘T, ⌘T, scrollback keys);
  - the hook is compiled only in Debug (`#if DEBUG` in every file, `LiveFreeTests.appHookFilesAreDebugOnly`), starts
    only with the launch argument `-KiteLiveCheckHook` and a bundle id ending in `.agentcheck`, and Release builds
    are gated by `scripts/check-livecheck-hooks.sh <app> absent` (`make release-build`, `scripts/dist.sh`;
    `make build` requires it present so the pattern cannot rot; `scripts/test-check-livecheck-hooks.sh` in
    `make test`);
  - steps without a background route (pointer events: click, drag, scroll, hover; keys to the open panel's service;
    AXRaise, which would put the copy over the person's windows) throw `needsIdle` and the check is NOT RUN
    "needs idle: …"; those checks keep using `--mode classic` while the person is away;
  - screenshots are taken by window id while covered; a fully covered window gets a note, because the Kite terminal
    drops its pixels while not visible (SwiftUI content stays current);
  - `FocusStealWatch` polls the frontmost app and logs "FOCUS TAKEN" when the copy comes to the front within 2 s of a
    harness step; "focus takes" counts those (should be 0).
  - New checks written for it: `LF.terms`, `LF.chat`, `LF.rail`.
- **Alternatives considered:**
  - A separate macOS user or session for live checks: needs creating a user and system settings (fast user
    switching, TCC grants for that user) — outside what agents may do, and the PO would have to set it up; kept as a
    proposal.
  - CGEvents posted to the copy's PID while it is in the background: an inactive app has no key window, so key events
    are dropped and menu key equivalents do nothing.
  - Making the copy's window key without activating the app: AppKit does not give an inactive app a key window;
    setting AXMain on the window did not enable the menu items (measured).
  - Command channel over a localhost socket: rejected (no network, CLAUDE.md §6). Over the copy's defaults domain:
    slower and racy; distributed notifications are local and immediate.
  - Hook actions for every menu command: rejected; only the routes checks need, so the Debug surface stays small.
- **Consequences:** most terminal and AX-driven checks can run while the PO works; pointer-driven ones (hover
  tooltips, drags, PID-posted clicks) still need idle and are reported as such. Terminal pixels in screenshots need
  the window at least partly visible. A ⌘ shortcut that has no background route fails loudly ("needs idle") rather
  than silently. When a new background check needs another ⌘ action, add it to `LiveCheckKeyActions`.
