/// Where a shortcut acts: a menu item of the whole app, or a key handled only by one focused view.
enum ShortcutContext: Hashable, Sendable, CaseIterable {
    /// A main-menu key equivalent: AppKit offers it to the menu wherever the keyboard focus is.
    case global
    /// Handled only while an editor has keyboard focus (an `EditorKeyCommand`).
    case editor
    /// Handled only while the file tree list has keyboard focus (`onKeyPress`, or a menu item enabled only then).
    case fileTree
    /// A menu item enabled only while the Changes list has keyboard focus, or the commit key, which also acts in the
    /// commit message field.
    case changes
    /// Handled only while a diff tab's lines have keyboard focus (an `EditorKeyCommand`), or while the Changes list has
    /// it and a diff tab is active.
    case diff
    /// A menu item enabled only while a terminal view has keyboard focus (brief 49 Peer 4, plan 49 §7.4): Previous /
    /// Next Prompt and Clear Terminal. With the terminal focused the menu takes the key, so the running program never
    /// receives it; elsewhere the item is disabled and the key keeps its usual meaning (⌘↑ / ⌘↓ in the editor).
    case terminal
    /// A main-menu key equivalent that never takes a key without ⌘ from a focused terminal (step 50 A7, FR-TERM-34):
    /// while a terminal view has keyboard focus such a key is taken off its item (`Keymap.menuShortcut(for:
    /// terminalFocused:)`), so the running program receives it (JetBrains ⌃⇧- is ⌃_, Claude Code's undo); the item
    /// stays. Elsewhere, and for a ⌘ key of the same action (Kite classic ⌘+), it acts as `.global`; for conflicts it
    /// counts as `.global`.
    case globalExceptTerminal

    /// Two bindings in these contexts can receive the same key press. `global` overlaps every context; the focused
    /// views' own contexts do not overlap each other (only one view has keyboard focus), except `diff` and `changes`:
    /// the list also takes the diff's keys. `terminal` overlaps only the two global contexts and itself.
    func overlaps(_ other: ShortcutContext) -> Bool {
        isGlobal || other.isGlobal || self == other || Set([self, other]) == [.diff, .changes]
    }

    /// `global` and `globalExceptTerminal`: a main-menu key that can act wherever the focus is.
    private var isGlobal: Bool {
        self == .global || self == .globalExceptTerminal
    }
}
