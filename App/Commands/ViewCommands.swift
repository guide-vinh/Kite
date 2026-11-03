import SwiftUI

/// View > Bigger, Smaller and Actual Size (JetBrains ⌃⇧= / ⌃⇧- / ⌃⇧0, Kite classic ⌘+ / ⌘− / ⌘0; keys from the
/// current keymap) for the code fonts: the editor and terminal sizes move
/// together (`CodeFontZoom`) in the shared settings model, so every open editor and terminal of every window follows.
/// Each item is disabled when it would change nothing: Bigger with either size at `Limits.maxCodeFontSize`, Smaller
/// with either at the min, Actual Size with both at their defaults. The second Bigger key, ⌘=, is a hidden AppKit item
/// next to Bigger (`CodeFontBiggerAlias`, installed by the app delegate).
///
/// Placement: the top of SwiftUI's View menu (before its toolbar group). ⌘0 is not used by any SwiftUI default item
/// in Kite's menus (no toolbar or sidebar commands), checked in the hosted app by `ViewMenuTests`.
struct ViewCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset is a new input and SwiftUI
    /// rebuilds the items' key equivalents).
    let keymap: Keymap
    let appearance: AppearanceSettingsViewModel

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Button {
                appearance.makeCodeFontBigger()
            } label: {
                Text("menu.view.bigger")
            }
            .keyboardShortcut(keymap.shortcut(for: .codeFontBigger))
            .disabled(!appearance.canMakeCodeFontBigger)
            Button {
                appearance.makeCodeFontSmaller()
            } label: {
                Text("menu.view.smaller")
            }
            .keyboardShortcut(keymap.shortcut(for: .codeFontSmaller))
            .disabled(!appearance.canMakeCodeFontSmaller)
            Button {
                appearance.resetCodeFontSize()
            } label: {
                Text("menu.view.actualSize")
            }
            .keyboardShortcut(keymap.shortcut(for: .codeFontActualSize))
            .disabled(appearance.isCodeFontActualSize)
            Divider()
        }
    }
}
