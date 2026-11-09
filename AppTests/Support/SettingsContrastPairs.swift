@testable import Kite

/// The pairs the Settings window draws in its window theme (`SettingsPane` on `ContentBackground`). Part of
/// `UIContrastPairs.all`, so they are asserted for every theme × appearance at the same thresholds.
@MainActor
enum SettingsContrastPairs {
    typealias Surface = UIContrastBackdrops

    private static func fieldPlate(_ scope: ContrastScope) throws -> RGBA {
        try Surface.asset(SettingsControlStyle.textFieldFill, scope)
    }

    static var all: [ContrastPair] {
        [
            UIContrastPairs.pair("Settings labels, theme card names (label on content)", WCAGContrast.text) {
                try (Surface.label($0), [Surface.main($0)])
            },
            UIContrastPairs.pair("Settings General note (secondary on content)", WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.main($0)])
            },
            UIContrastPairs.pair("Keymap search text (label on the field plate)", WCAGContrast.text) {
                try (Surface.asset(SettingsControlStyle.textFieldText, $0), [fieldPlate($0)])
            },
            UIContrastPairs.pair("Keymap search placeholder (secondary on the field plate)", WCAGContrast.text) {
                try (Surface.asset(SettingsControlStyle.textFieldPlaceholder, $0), [fieldPlate($0)])
            },
            UIContrastPairs.pair("Selected theme card ring (AccentColor on content)", WCAGContrast.nonText) {
                try (Surface.asset(.accentColor, $0), [Surface.main($0)])
            },
            UIContrastPairs.pair(
                "Selected theme check mark (white on PrimaryButtonFill)",
                WCAGContrast.nonText
            ) {
                try (Surface.onSelection($0), [Surface.asset(.primaryButtonFill, $0)])
            },
        ]
    }
}
