import ApplicationServices
import Foundation
import LiveCheckCore

/// Text dump of the copy's whole menu bar (read-only; no menu is opened): one line per item, indented by level,
/// `title  [enabled|disabled]  shortcut`, separators as `—`.
@MainActor
enum MenuBarDump {
    static func dump(_ app: AXElement) -> String {
        guard let bar = app.menuBar else { return "(no menu bar)" }
        var lines: [String] = []
        for item in bar.children {
            lines.append(item.title ?? "?")
            for menu in item.children where menu.role == kAXMenuRole {
                visit(menu, depth: 1, lines: &lines)
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func visit(_ menu: AXElement, depth: Int, lines: inout [String]) {
        guard depth <= Limits.menuDumpMaxDepth else { return }
        for item in menu.children {
            lines.append(String(repeating: "  ", count: depth) + describe(item))
            for submenu in item.children where submenu.role == kAXMenuRole {
                visit(submenu, depth: depth + 1, lines: &lines)
            }
        }
    }

    static func describe(_ item: AXElement) -> String {
        let title = item.title ?? ""
        if title.isEmpty, item.isEnabled != true {
            return "—"
        }
        var parts = [title.isEmpty ? "(untitled)" : title, item.isEnabled == true ? "[enabled]" : "[disabled]"]
        let shortcut = MenuShortcut.text(
            character: item.string(kAXMenuItemCmdCharAttribute),
            modifiers: (item.attribute(kAXMenuItemCmdModifiersAttribute) as? NSNumber)?.intValue,
            glyph: (item.attribute(kAXMenuItemCmdGlyphAttribute) as? NSNumber)?.intValue
        )
        if let shortcut {
            parts.append(shortcut)
        }
        if let mark = item.string(kAXMenuItemMarkCharAttribute), !mark.isEmpty {
            parts.append("mark \(mark)")
        }
        return parts.joined(separator: "  ")
    }
}
