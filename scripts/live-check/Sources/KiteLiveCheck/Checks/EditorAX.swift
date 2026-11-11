import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Read-only Accessibility helpers of the editor-group checks: bounded searches by name, frames, text ranges and
/// menu-item state. Nothing here sends input (that is `InputGate`'s alone).
@MainActor
enum EditorAX {
    static let markCharAttribute = "AXMenuItemMarkChar"
    static let cmdCharAttribute = "AXMenuItemCmdChar"
    static let cmdModifiersAttribute = "AXMenuItemCmdModifiers"
    static let boundsForRangeAttribute = "AXBoundsForRange"
    /// Roles the HIServices headers have no constant for in Swift.
    static let scrollAreaRole = "AXScrollArea"
    static let linkRole = "AXLink"

    /// Every element under `root` (bounded by `EditorLimits.windowSearchDepth` and `Limits.axSearchMaxNodes`) that
    /// satisfies `predicate`.
    static func all(under root: AXElement, _ predicate: (AXElement) -> Bool) -> [AXElement] {
        AXSearch.all(AXQuery(), under: root, maxDepth: EditorLimits.windowSearchDepth).filter(predicate)
    }

    static func first(under root: AXElement, _ predicate: (AXElement) -> Bool) -> AXElement? {
        all(under: root, predicate).first
    }

    /// Title, label and value of an element, the texts a person would read for it.
    static func names(_ element: AXElement) -> [String] {
        [element.title, element.label, element.valueText].compactMap(\.self)
    }

    /// The first element named exactly `name` (title, label or value), optionally of one of `roles`.
    static func named(_ name: String, roles: Set<String>? = nil, under root: AXElement) -> AXElement? {
        first(under: root) { element in
            names(element).contains(name) && (roles.map { $0.contains(element.role ?? "") } ?? true)
        }
    }

    /// The first element whose title or label starts with `prefix`, optionally of one of `roles`.
    static func named(prefix: String, roles: Set<String>? = nil, under root: AXElement) -> AXElement? {
        first(under: root) { element in
            [element.title, element.label].compactMap(\.self).contains { $0.hasPrefix(prefix) }
                && (roles.map { $0.contains(element.role ?? "") } ?? true)
        }
    }

    /// Global frame (top-left origin) from `AXPosition` and `AXSize`.
    static func frame(_ element: AXElement) -> CGRect? {
        guard let position = point(element.attribute(kAXPositionAttribute)),
              let size = size(element.attribute(kAXSizeAttribute))
        else { return nil }
        return CGRect(origin: position, size: size)
    }

    static func selectedRange(_ element: AXElement) -> NSRange? {
        guard let value = axValue(element.attribute(kAXSelectedTextRangeAttribute)) else { return nil }
        var range = CFRange()
        guard AXValueGetValue(value, .cfRange, &range) else { return nil }
        return NSRange(location: range.location, length: range.length)
    }

    /// The laid-out frame of a text range (`AXBoundsForRange`), global, top-left origin.
    static func bounds(of range: NSRange, in element: AXElement) -> CGRect? {
        guard let parameter = rangeValue(range) else { return nil }
        var result: CFTypeRef?
        let status = AXUIElementCopyParameterizedAttributeValue(
            element.raw, boundsForRangeAttribute as CFString, parameter, &result
        )
        guard status == .success, let value = axValue(result) else { return nil }
        var rect = CGRect.zero
        return AXValueGetValue(value, .cgRect, &rect) ? rect : nil
    }

    static func rangeValue(_ range: NSRange) -> AXValue? {
        var cfRange = CFRange(location: range.location, length: range.length)
        return AXValueCreate(.cfRange, &cfRange)
    }

    static func sizeValue(_ size: CGSize) -> AXValue? {
        var value = size
        return AXValueCreate(.cgSize, &value)
    }

    static func size(_ value: CFTypeRef?) -> CGSize? {
        guard let value = axValue(value) else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value, .cgSize, &size) ? size : nil
    }

    // MARK: Menus

    static func menuItem(_ path: [String], in app: AXElement) -> AXElement? {
        AXSearch.menuItem(path: path, in: app)
    }

    /// The item of menu `menu` whose title starts with `prefix` ("Undo Typing" for "Undo").
    static func menuItem(in menu: String, titlePrefix prefix: String, app: AXElement) -> AXElement? {
        let titles = AXSearch.menuTitles(path: [menu], in: app)
        guard let title = titles.first(where: { $0.hasPrefix(prefix) }) else { return nil }
        return menuItem([menu, title], in: app)
    }

    /// A checkmark item is checked (`AXMenuItemMarkChar` is set).
    static func isChecked(_ item: AXElement) -> Bool {
        !(item.string(markCharAttribute) ?? "").isEmpty
    }

    /// The key that triggers `item` in the current keymap.
    static func keyStroke(of item: AXElement) -> KeyStroke? {
        let modifiers = (item.attribute(cmdModifiersAttribute) as? NSNumber)?.intValue
        return EditorMenuKey.stroke(character: item.string(cmdCharAttribute), modifiers: modifiers)
    }

    /// The app menu's title (the copy's name), the first item after the Apple menu.
    static func appMenuTitle(_ app: AXElement) -> String? {
        app.menuBar?.children.dropFirst().first?.title
    }

    // MARK: Values

    private static func axValue(_ value: CFTypeRef?) -> AXValue? {
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXValue.self)
    }

    private static func point(_ value: CFTypeRef?) -> CGPoint? {
        guard let value = axValue(value) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value, .cgPoint, &point) ? point : nil
    }
}
