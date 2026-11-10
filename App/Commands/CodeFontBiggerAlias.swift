import AppKit

/// The second View > Bigger key (Kite classic: ⌘=, as Bigger itself is ⌘+, which needs Shift on most layouts): a
/// hidden AppKit item right after the SwiftUI Bigger item (`HiddenMenuAlias`, which also keeps it in place when
/// SwiftUI rebuilds the View menu). Its key comes from the keymap (`codeFontBiggerAlternate`; unbound in JetBrains).
///
/// It runs the Bigger item itself (`performActionForItem`, as `ChangesToolWindowAlias` does), so it changes exactly
/// the sizes Bigger does for the key window's focus (`ViewCommands` reads `\.workspace`, `CodeFontZoomTarget`), and
/// it is enabled exactly when Bigger is.
@MainActor
final class CodeFontBiggerAlias: HiddenMenuAlias {
    /// Identifies the alias item in the main menu (tests find it by it).
    static let identifier = NSUserInterfaceItemIdentifier("kite.view.codeFontBiggerAlias")

    private let mainMenu: @MainActor () -> NSMenu?

    /// - Parameter mainMenu: where the Bigger item is looked up when the alias runs (the app's main menu).
    init(keymapSettings: KeymapSettingsViewModel, mainMenu: @escaping @MainActor () -> NSMenu?) {
        self.mainMenu = mainMenu
        super.init(
            identifier: Self.identifier,
            title: String(localized: "menu.view.bigger"),
            primary: .codeFontBigger,
            alternate: .codeFontBiggerAlternate,
            action: #selector(CodeFontBiggerAlias.makeCodeFontBigger(_:)),
            keymapSettings: keymapSettings
        )
    }

    /// Runs the Bigger item (nothing when the menu has none).
    @objc func makeCodeFontBigger(_: Any?) {
        guard let bigger = biggerItem(), let menu = bigger.menu else {
            return
        }
        menu.performActionForItem(at: menu.index(of: bigger))
    }

    /// Enabled exactly when Bigger is (disabled at the max size of the focus's target).
    override func isAliasEnabled() -> Bool {
        biggerItem()?.isEnabled ?? false
    }

    private func biggerItem() -> NSMenuItem? {
        mainMenu().flatMap(primaryItem(in:))
    }
}
