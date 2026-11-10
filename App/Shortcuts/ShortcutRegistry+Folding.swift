import SwiftUI

/// The keys of View > Fold, Unfold, Fold All and Unfold All (step 44 item 5, code folding). Each menu item is disabled
/// unless an editor has keyboard focus (`EditorFoldCommands`), so elsewhere the key goes on to the focused view.
extension ShortcutRegistry {
    // ⌘- / ⌘= and ⇧⌘- / ⇧⌘=, IntelliJ's Collapse / Expand and Collapse All / Expand All (its ⌘+ is ⌘= without
    // Shift). Free in the preset: its code font keys are ⌃⇧- / ⌃⇧= and it has no Bigger alias (`Keymap.conflicts()`).
    static let foldRegionJetBrains = Shortcut(key: "-", modifiers: [.command])
    static let unfoldRegionJetBrains = Shortcut(key: "=", modifiers: [.command])
    static let foldAllJetBrains = Shortcut(key: "-", modifiers: [.command, .shift])
    static let unfoldAllJetBrains = Shortcut(key: "=", modifiers: [.command, .shift])
    // ⌥⌘← / ⌥⌘→ and ⌥⇧⌘← / ⌥⇧⌘→, Xcode's Fold / Unfold and Fold All / Unfold All. IntelliJ's keys cannot be used in
    // this preset: ⌘- / ⌘= are its code font Smaller and second Bigger key (`CodeFontBiggerAlias`).
    static let foldRegionKiteClassic = Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [.option, .command])
    static let unfoldRegionKiteClassic = Shortcut(
        key: KeyEquivalent.rightArrow.character, modifiers: [.option, .command]
    )
    static let foldAllKiteClassic = Shortcut(
        key: KeyEquivalent.leftArrow.character, modifiers: [.option, .shift, .command]
    )
    static let unfoldAllKiteClassic = Shortcut(
        key: KeyEquivalent.rightArrow.character, modifiers: [.option, .shift, .command]
    )
}
