import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Settings tab chips at every UI text size (brief 30 C): the chip is the larger of the scaled width and 72 pt, so
/// only Small changes (68 → 72), and the row of chips (all six tabs since step 50's Shell) fits the Settings window
/// in English and Vietnamese.
@MainActor
struct SettingsTabChipWidthTests {
    private static let tabKeys = [
        "settings.tab.general", "settings.tab.editor", "settings.tab.appearance", "settings.tab.terminal",
        "settings.tab.shell", "settings.tab.keymap",
    ]

    @Test func chipWidthAtEverySize() {
        let widths = UITextSize.allCases.map { Layout.settingsTabChipWidth(at: $0.scale) }
        #expect(widths == [72, 76, 87, 99])
    }

    @Test(arguments: ["en", "vi"])
    func labelsFitTheSmallChip(locale: String) throws {
        let scale = UITextSize.small.scale
        let bundle = try LocalizationBundle.bundle(for: locale)
        let font = NSFont.systemFont(
            ofSize: scale.resolvedSize(Typography.settingsTabLabel(selected: true)),
            weight: .semibold
        )
        let chip = Layout.settingsTabChipWidth(at: scale)
        for key in Self.tabKeys {
            let title = bundle.localizedString(forKey: key, value: nil, table: "Settings")
            let width = (title as NSString).size(withAttributes: [.font: font]).width
            #expect(width <= chip, "\(locale) \(title): \(width) of \(chip)")
        }
    }

    /// The whole row (every tab's chip and the gaps between them) fits the Settings window at every text size.
    @Test(arguments: UITextSize.allCases)
    func rowFitsTheWindow(size: UITextSize) {
        let scale = size.scale
        let count = CGFloat(SettingsTab.allCases.count)
        let row = count * Layout.settingsTabChipWidth(at: scale) + (count - 1) * scale.length(Layout.settingsTabSpacing)
        #expect(row <= scale.length(Layout.settingsWindowWidth), "\(size): \(row)")
    }
}
