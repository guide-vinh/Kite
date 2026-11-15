import ApplicationServices
import Foundation
import UX1CheckCore

/// Finds the copy's menu items through AX (no menu is opened) and reads their key equivalents, so key checks press
/// the copy's own shortcut for the action.
@MainActor
struct MenuReader {
    let reader: AXReader

    struct Item {
        let element: AXUIElement
        let title: String
        let chord: KeyChord?
        let enabled: Bool
    }

    /// `path` = menu bar title, then item titles; falls back to the last title anywhere in the menus.
    func item(_ path: [String]) -> Item? {
        guard let bar = AXReader.element(AXReader.attribute(reader.app, kAXMenuBarAttribute)) else { return nil }
        if let exact = walk(bar, path: path) {
            return describe(exact)
        }
        guard let last = path.last else { return nil }
        return search(bar, title: last, depth: 0).map(describe)
    }

    private func walk(_ start: AXUIElement, path: [String]) -> AXUIElement? {
        var current = start
        for title in path {
            guard let next = itemChildren(current).first(where: { AXReader.string($0, kAXTitleAttribute) == title })
            else {
                return nil
            }
            current = next
        }
        return current
    }

    /// Menu bar items and menu items, looking through the AXMenu level between them.
    private func itemChildren(_ element: AXUIElement) -> [AXUIElement] {
        AXReader.children(element).flatMap { child -> [AXUIElement] in
            AXReader.string(child, kAXRoleAttribute) == "AXMenu" ? AXReader.children(child) : [child]
        }
    }

    private func search(_ element: AXUIElement, title: String, depth: Int) -> AXUIElement? {
        guard depth < Limits.axMaxDepth else { return nil }
        for child in itemChildren(element) {
            if AXReader.string(child, kAXTitleAttribute) == title {
                return child
            }
            if let found = search(child, title: title, depth: depth + 1) {
                return found
            }
        }
        return nil
    }

    private func describe(_ element: AXUIElement) -> Item {
        let char = AXReader.string(element, kAXMenuItemCmdCharAttribute)
        let virtualKey = (AXReader.attribute(element, kAXMenuItemCmdVirtualKeyAttribute) as? NSNumber)?.intValue
        let modifiers = (AXReader.attribute(element, kAXMenuItemCmdModifiersAttribute) as? NSNumber)?.intValue ?? 0
        let chord = (char?.isEmpty ?? true) && virtualKey == nil
            ? nil : KeyChord.fromMenu(cmdChar: char, virtualKey: virtualKey, modifiers: modifiers)
        return Item(
            element: element, title: AXReader.string(element, kAXTitleAttribute) ?? "", chord: chord,
            enabled: (AXReader.attribute(element, kAXEnabledAttribute) as? NSNumber)?.boolValue ?? false
        )
    }
}
