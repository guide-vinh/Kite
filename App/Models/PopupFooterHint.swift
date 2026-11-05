import SwiftUI

/// One key cap hint in a popup card's footer (Floating Glass spec §2 "Popups": "↑↓ Navigate   ↩ Open"): the keys as
/// menus show them (`Shortcut.displayText`, so the glyphs come from the string tables) and what they do. These keys
/// are the popups' own field keys (`QuickOpenFieldModel`, `FindPopupKeys`), the same in every keymap preset.
struct PopupFooterHint: Identifiable {
    let keys: [Shortcut]
    let title: Text

    var id: [Shortcut] {
        keys
    }

    /// The key cap's text ("↑↓", "↩", "⌘↩").
    func keyCapText(bundle: Bundle = .main, locale: Locale = .current) -> String {
        keys.map { $0.displayText(bundle: bundle, locale: locale) }.joined()
    }

    /// ↑ ↓ move the selection.
    static var navigate: PopupFooterHint {
        PopupFooterHint(
            keys: [
                Shortcut(key: KeyEquivalent.upArrow.character, modifiers: []),
                Shortcut(key: KeyEquivalent.downArrow.character, modifiers: []),
            ],
            title: Text("popup.footer.navigate", tableName: "Search")
        )
    }

    /// Return opens the selected item and closes the popup.
    static var open: PopupFooterHint {
        PopupFooterHint(
            keys: [Shortcut(key: KeyEquivalent.return.character, modifiers: [])],
            title: Text("popup.footer.open", tableName: "Search")
        )
    }

    /// ⌘↩ opens the selected line and keeps Find in Files open.
    static var openAndKeep: PopupFooterHint {
        PopupFooterHint(
            keys: [Shortcut(key: KeyEquivalent.return.character, modifiers: [.command])],
            title: Text("popup.footer.openKeep", tableName: "Search")
        )
    }

    /// Esc closes the popup.
    static var close: PopupFooterHint {
        PopupFooterHint(
            keys: [Shortcut(key: KeyEquivalent.escape.character, modifiers: [])],
            title: Text("popup.footer.close", tableName: "Search")
        )
    }

    /// The footer of Quick Open, Recent Files and Search Everywhere.
    static var listFooter: [PopupFooterHint] {
        [.navigate, .open, .close]
    }

    /// The footer of Find in Files.
    static var findFooter: [PopupFooterHint] {
        [.navigate, .open, .openAndKeep, .close]
    }
}
