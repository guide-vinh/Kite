import ApplicationServices
import Foundation
import LiveCheckCore

/// Reading the copy's menu bar for the L2 checks (no menu is opened): an item's shortcut as text (`MenuShortcut`, from
/// `AXMenuItemCmdChar` / `…CmdModifiers` / `…CmdGlyph`) and a menu's titles in order.
@MainActor
enum L2Menu {
    static let cmdGlyphAttribute = "AXMenuItemCmdGlyph"

    static func shortcut(of item: AXElement) -> String? {
        MenuShortcut.text(
            character: item.string(EditorAX.cmdCharAttribute),
            modifiers: (item.attribute(EditorAX.cmdModifiersAttribute) as? NSNumber)?.intValue,
            glyph: (item.attribute(cmdGlyphAttribute) as? NSNumber)?.intValue
        )
    }

    /// `title` comes right after `previous` in menu `menu` (separators count as items).
    static func follows(_ title: String, _ previous: String, in menu: String, app: AXElement) -> (Bool, String) {
        let titles = AXSearch.menuTitles(path: [menu], in: app)
        guard let first = titles.firstIndex(of: previous), let second = titles.firstIndex(of: title) else {
            return (false, "\(menu) menu: \(titles.joined(separator: " | "))")
        }
        return (second == first + 1, "\(previous) at \(first), \(title) at \(second)")
    }
}
