import SwiftUI

/// View > Bigger, Smaller and Actual Size (JetBrains ⌃⇧= / ⌃⇧- / ⌃⇧0, Kite classic ⌘+ / ⌘− / ⌘0; keys from the
/// current keymap) for the code fonts, in the shared settings model, so every open editor and terminal of every window
/// follows. The key project window's focus picks the sizes (`CodeFontZoomTarget`, brief 42 B): its terminal focused,
/// only the terminal size; its editor focused, only the editor size; otherwise both together (`CodeFontZoom`).
/// Each item is disabled when it would change nothing for that target: Bigger with a targeted size at
/// `Limits.maxCodeFontSize`, Smaller with one at the min, Actual Size with the targeted sizes at their defaults. The
/// second Bigger key, ⌘=, is a hidden AppKit item next to Bigger that runs it (`CodeFontBiggerAlias`, installed by the
/// app delegate). With the terminal focused, JetBrains' ⌃⇧= / ⌃⇧- / ⌃⇧0 are taken off the items (step 50 A7,
/// `Keymap.menuShortcut(for:terminalFocused:)`): the program gets them (⌃⇧- is ⌃_), the items stay clickable.
///
/// Placement: the top of SwiftUI's View menu (before its toolbar group). ⌘0 is not used by any SwiftUI default item
/// in Kite's menus (no toolbar or sidebar commands), checked in the hosted app by `ViewMenuTests`.
struct ViewCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    let appearance: AppearanceSettingsViewModel
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        let target = CodeFontZoomTarget(focusIn: workspace)
        CommandGroup(before: .toolbar) {
            // The actions read the focus again when they fire (the item may run from a key before a re-render).
            Button {
                appearance.makeCodeFontBigger(for: CodeFontZoomTarget(focusIn: workspace))
            } label: {
                Text("menu.view.bigger")
            }
            .keyboardShortcut(keymap.menuShortcut(for: .codeFontBigger, terminalFocused: target == .terminal))
            .disabled(!appearance.canMakeCodeFontBigger(for: target))
            Button {
                appearance.makeCodeFontSmaller(for: CodeFontZoomTarget(focusIn: workspace))
            } label: {
                Text("menu.view.smaller")
            }
            .keyboardShortcut(keymap.menuShortcut(for: .codeFontSmaller, terminalFocused: target == .terminal))
            .disabled(!appearance.canMakeCodeFontSmaller(for: target))
            Button {
                appearance.resetCodeFontSize(for: CodeFontZoomTarget(focusIn: workspace))
            } label: {
                Text("menu.view.actualSize")
            }
            .keyboardShortcut(keymap.menuShortcut(for: .codeFontActualSize, terminalFocused: target == .terminal))
            .disabled(appearance.isCodeFontActualSize(for: target))
            Divider()
        }
    }
}
