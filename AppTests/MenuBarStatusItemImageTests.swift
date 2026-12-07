import AppKit
@testable import Kite
import Testing

/// The status item's picture: a template at menu bar height, as wide as its text needs.
@MainActor
struct MenuBarStatusItemImageTests {
    private static func image(_ sample: AccountUsageSample, language: String = "en") throws -> NSImage {
        let text = try MenuBarUsageText(
            bundle: LocalizationBundle.bundle(for: language), locale: Locale(identifier: language)
        )
        return try #require(MenuBarStatusItemImage.make(MenuBarStatusItemContent(
            state: .idle, numbers: MenuBarUsageNumber.shown(of: sample.accounts), accessibilityLabel: "", text: text
        )))
    }

    @Test func withoutANumberItIsTheIconAlone() throws {
        let icon = try #require(NSImage(named: ImageAssetName.menuBarIdle.rawValue))
        #expect(try Self.image(.noData).size == icon.size)
    }

    /// A crowded menu bar hides the items that do not fit, so the widths stay small: the number alone under twice the
    /// week's, and even both numbers under 130 pt.
    @Test(arguments: ["en", "vi"])
    func thePictureIsATemplateOfModestWidth(language: String) throws {
        let widths: [(AccountUsageSample, CGFloat)] = [(.normal, 50), (.stale, 58), (.weekNear, 86), (.bothNear, 130)]
        for (sample, limit) in widths {
            let image = try Self.image(sample, language: language)
            #expect(image.isTemplate)
            #expect(image.size.width <= limit, "\(sample): \(image.size.width)")
            #expect(image.size.height <= NSStatusBar.system.thickness)
        }
    }
}
