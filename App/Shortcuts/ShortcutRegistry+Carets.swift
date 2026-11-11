/// The keys of Edit > Select Next Occurrence (step 44 item 4, multiple carets). ⌘D, the key of this action in VS
/// Code and Sublime Text, is Duplicate Line in both presets, so each preset uses its own IDE's key.
extension ShortcutRegistry {
    /// ⌃G, IntelliJ's Add Selection for Next Occurrence. Free in the preset (`Keymap.conflicts()`,
    /// `ShortcutRegistryTests`) and not a system key. A menu item disabled unless an editor has keyboard focus, so
    /// elsewhere the key goes on to the focused view (the terminal keeps ⌃G).
    static let selectNextOccurrenceJetBrains = Shortcut(key: "g", modifiers: [.control])
    /// ⌥⌘E, Xcode's Select Next Occurrence. Free in the preset next to ⌘E (Use Selection for Find); disabled like the
    /// JetBrains key outside a focused editor.
    static let selectNextOccurrenceKiteClassic = Shortcut(key: "e", modifiers: [.option, .command])
}
