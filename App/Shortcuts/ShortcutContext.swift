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

    /// Two bindings in these contexts can receive the same key press. `global` overlaps every context; the focused
    /// views' own contexts never overlap each other (only one view has keyboard focus).
    func overlaps(_ other: ShortcutContext) -> Bool {
        self == .global || other == .global || self == other
    }
}
