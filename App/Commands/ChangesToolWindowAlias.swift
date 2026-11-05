import AppKit

/// The second key of View > Tool Windows > Changes (JetBrains ⌘9, IntelliJ's Git tool window; Changes itself is ⌘0,
/// the Commit tool window): a hidden AppKit item right after the SwiftUI Changes item (`HiddenMenuAlias`). Its key
/// comes from the keymap (`showChangesToolWindowAlternate`; unbound in Kite classic).
///
/// It runs the Changes item itself (`performActionForItem`), so it acts on the key project window exactly as that
/// item does (`ToolWindowCommands` reads `\.workspace`), and it is enabled exactly when that item is (disabled
/// without a key project window).
@MainActor
final class ChangesToolWindowAlias: HiddenMenuAlias {
    /// Identifies the alias item in the main menu (tests find it by it).
    static let identifier = NSUserInterfaceItemIdentifier("kite.view.changesToolWindowAlias")

    private let mainMenu: @MainActor () -> NSMenu?

    /// - Parameter mainMenu: where the Changes item is looked up when the alias runs (the app's main menu).
    init(keymapSettings: KeymapSettingsViewModel, mainMenu: @escaping @MainActor () -> NSMenu?) {
        self.mainMenu = mainMenu
        super.init(
            identifier: Self.identifier,
            title: ToolWindow.changes.title(),
            primary: .showChangesToolWindow,
            alternate: .showChangesToolWindowAlternate,
            action: #selector(ChangesToolWindowAlias.showChanges(_:)),
            keymapSettings: keymapSettings
        )
    }

    /// Runs the Changes item (nothing when the menu has none).
    @objc func showChanges(_: Any?) {
        guard let changes = changesItem(), let menu = changes.menu else {
            return
        }
        menu.performActionForItem(at: menu.index(of: changes))
    }

    /// Enabled exactly when the Changes item is.
    override func isAliasEnabled() -> Bool {
        changesItem()?.isEnabled ?? false
    }

    private func changesItem() -> NSMenuItem? {
        mainMenu().flatMap(primaryItem(in:))
    }
}
