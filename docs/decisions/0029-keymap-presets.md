# 0029 — Keymap presets: JetBrains (macOS) default, Kite classic, one registry
- **Status:** Accepted (pending Supervisor review of step 25 round A1)
- **Date:** 2026-11-02

## Context
- The user chose a JetBrains-style keymap, tool windows and Search Everywhere for Phase 2 (`../DECISIONS.md`,
  2026-11-02 "Resume: Phase 2 scope chosen by the user"). Brief `../slp/briefs/25-keymap-search-everywhere.md`.
- Before this step `ShortcutRegistry` was one exhaustive switch with one key per action (Xcode / VS Code style), read
  statically by every menu command and view.

## Decision
- **Two immutable presets in the one registry.** `ShortcutRegistry.keymap(for:)` returns a `Keymap` (preset →
  `ShortcutBinding`s: action, shortcut, context) for **JetBrains (macOS)** (the default) or **Kite classic** (the old
  keys, unchanged). Each preset is an exhaustive switch over `ShortcutAction` returning `Shortcut?` (`nil` = unbound),
  so a new action does not compile until both presets decide. The tables are constants, not state.
- **Contexts and the conflict rule.** `ShortcutContext` is `global` (a menu item), `editor` (an `EditorKeyCommand` of
  the focused editor) or `fileTree` (the focused tree's `onKeyPress`, or a menu item enabled only with tree focus).
  Two bindings conflict when their shortcuts are equal and their contexts overlap; `global` overlaps everything.
  `Keymap.conflicts()` also reports keys from one reserved list (`ShortcutRegistry.reservedSystemShortcuts`).
- **⌘⌫ under JetBrains.** Move to Trash stays the one routed File-menu item (enabled only with tree focus,
  `TrashCommandRouter`); Delete Line (round A2) is an editor key command. The focused editor's `performKeyEquivalent`
  runs its key commands before AppKit asks the main menu, so no two menu items share ⌘⌫ and nothing relies on how
  AppKit picks between two items with the same key.
- **One setting, one view model.** `AppSettings.keymapPreset` (default `.jetBrains`, defined once);
  `KeymapSettingsViewModel` in `AppEnvironment` (one instance) holds the current `Keymap`. Menu commands receive the
  `Keymap` value from `KiteApp` (a new preset is a new input); views read `\.keymap` from the environment
  (`.keymap(_:)` on every window root); the ⌘= alias observes the view model.
- **Menu refresh.** SwiftUI re-renders the commands at once but applies them to its `NSMenuItem`s only in
  `menuNeedsUpdate` (when a menu is opened); until then AppKit still matched the old preset's keys (measured in the
  hosted app). `MainMenuKeymapRefresher` therefore sends `menuNeedsUpdate` to each top-level menu after every preset
  change. Because that can rebuild the View menu while no event follows, the app delegate also re-installs the ⌘=
  alias when any menu item is added, removed or changed (coalesced, a no-op while it is in place), and appends it at
  once when SwiftUI inserts Bigger during a rebuild inside a key search (ADR 0028, step 25 fix round A1-2).
- **Keys beyond characters.** `Shortcut.key` holds AppKit's function-key characters (`NSF12FunctionKey`, arrows);
  hints read "F12", "↑", "↓", "⇥" from the string catalog. Shifted keys (⌃⇧=, ⇧⌘O) are stored unshifted with Shift as a
  modifier, which is how AppKit matches real key events (through the keyboard layout); tests build real events with
  `CGEvent` → `NSEvent(cgEvent:)` (never posted).

## Alternatives considered
- **A single JetBrains map** (replace the old keys): rejected; existing users' muscle memory (⌘P, ⌘0) would break
  with no way back, and the classic table costs one switch.
- **A user-editable keymap** (record any key per action): rejected for now; it needs a key recorder, per-key conflict
  UI, persistence of a sparse override map and migration, which is far beyond "small and fast". Presets keep every
  key reviewable in the spec and testable for conflicts.
- **Two menu items with ⌘⌫** (tree and editor): rejected; which one AppKit takes when both are enabled is unverified
  behaviour.
- **A local `NSEvent` monitor for every key**: rejected; it bypasses menu enablement and the menu's key hints. Round C
  adds exactly one monitor, for double-⇧ only.

## Consequences
- Every hosted menu test reads the hosted app's current keymap (`MainMenuProbe.appKeymap()`); tests that switch the
  preset are serialized and restore it.
- Actions of later rounds (Replace, Go to Line, tool windows, Find Action, line edits, Recent Files) already have
  their keys and Keymap-tab rows; their menu items come with their behaviour (A2, B, C).
- Under JetBrains, ⌥F12 and ⌘E have no menu item until rounds B / A2, so until then those keys go to the focused
  view (the terminal's shell gets them).
