import SwiftUI

/// A modifier key that is part of a keyboard shortcut.
enum ShortcutModifier: Hashable, Sendable, CaseIterable {
    case command
    case shift
    case option
    case control

    var eventModifiers: EventModifiers {
        switch self {
        case .command: .command
        case .shift: .shift
        case .option: .option
        case .control: .control
        }
    }

    /// The order menus list modifier glyphs in: ⌃ ⌥ ⇧ ⌘.
    static let displayOrder: [ShortcutModifier] = [.control, .option, .shift, .command]

    /// The modifier's menu glyph (⌘, ⇧, ⌥, ⌃), from the string catalog.
    func glyph(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .command: String(localized: "shortcut.modifier.command", bundle: bundle, locale: locale)
        case .shift: String(localized: "shortcut.modifier.shift", bundle: bundle, locale: locale)
        case .option: String(localized: "shortcut.modifier.option", bundle: bundle, locale: locale)
        case .control: String(localized: "shortcut.modifier.control", bundle: bundle, locale: locale)
        }
    }
}
