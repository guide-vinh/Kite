import AppKit

/// The second View > Bigger key (Kite classic: ⌘=, as Bigger itself is ⌘+, which needs Shift on most layouts): a
/// hidden AppKit item right after the SwiftUI Bigger item (`HiddenMenuAlias`, which also keeps it in place when
/// SwiftUI rebuilds the View menu). Its key comes from the keymap (`codeFontBiggerAlternate`; unbound in JetBrains).
@MainActor
final class CodeFontBiggerAlias: HiddenMenuAlias {
    /// Identifies the alias item in the main menu (tests find it by it).
    static let identifier = NSUserInterfaceItemIdentifier("kite.view.codeFontBiggerAlias")

    private let appearance: AppearanceSettingsViewModel

    init(appearance: AppearanceSettingsViewModel, keymapSettings: KeymapSettingsViewModel) {
        self.appearance = appearance
        super.init(
            identifier: Self.identifier,
            title: String(localized: "menu.view.bigger"),
            primary: .codeFontBigger,
            alternate: .codeFontBiggerAlternate,
            action: #selector(CodeFontBiggerAlias.makeCodeFontBigger(_:)),
            keymapSettings: keymapSettings
        )
    }

    @objc func makeCodeFontBigger(_: Any?) {
        appearance.makeCodeFontBigger()
    }

    /// Enabled exactly when Bigger is (disabled at the max size).
    override func isAliasEnabled() -> Bool {
        appearance.canMakeCodeFontBigger
    }
}
