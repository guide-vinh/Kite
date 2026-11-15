import Foundation

/// Main-menu items that macOS adds to every app's Edit menu, which Search Everywhere does not list (UX2-31): they act
/// on a text selection, not on Kite. Matched by action selector name, never by (localized) title.
enum SystemMenuActions {
    /// A nested submenu holding an item with one of these actions is the system's own and is skipped whole: Writing
    /// Tools ("Show Writing Tools", then Proofread, Rewrite, Make Friendly…, whose actions are private).
    static let submenuMarkers: Set<String> = ["showWritingTools:"]

    /// Single items the system adds: Start Dictation…, Emoji & Symbols, and Show Writing Tools wherever it sits.
    static let items: Set<String> = ["startDictation:", "orderFrontCharacterPalette:", "showWritingTools:"]

    /// Whether an item with `action` is one of the system's own.
    static func isSystemItem(_ action: Selector?) -> Bool {
        action.map { items.contains(NSStringFromSelector($0)) } ?? false
    }

    /// Whether `actions` (a nested submenu's items) mark it as a system submenu.
    static func isSystemSubmenu(_ actions: [Selector?]) -> Bool {
        actions.contains { action in action.map { submenuMarkers.contains(NSStringFromSelector($0)) } ?? false }
    }
}
