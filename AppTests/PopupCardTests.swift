import CoreGraphics
@testable import Kite
import SwiftUI
import Testing

/// Piece E3 (handoff item 9): the level-3 popup card's values, its motion and its footer key caps.
@MainActor
struct PopupCardTests {
    @Test func cardFollowsTheSpec() {
        #expect(Layout.quickOpenWidth.base == 640)
        #expect(Layout.popupTopFromWindowTop == 120)
        #expect(Layout.quickOpenTopInset + Layout.titlebarRowHeight == Layout.popupTopFromWindowTop)
        #expect(Layout.Radius.popover == 12)
        #expect(Layout.quickOpenFieldHeight.base == 50)
        #expect(Layout.quickOpenFieldFontSize == TypeRamp.field)
        #expect(TypeRamp.field == 17)
        #expect(Layout.quickOpenRowHeight.base == 36)
        #expect(Layout.popupIconPlateSize.base == 24)
        #expect(Layout.popupFooterHeight.base == 34)
        #expect(Elevation.popover == ElevationShadow(offsetY: 18, blur: 48))
        #expect(Elevation.panelContact == ElevationShadow(offsetY: 1, blur: 3))
    }

    /// Scale 0.98 → 1 and fade over 160 ms; with Reduce Motion a 120 ms fade and no scale. Dismiss: 120 ms fade.
    @Test func motionFollowsTheSpec() {
        #expect(Motion.popupStartScale(reduceMotion: false) == 0.98)
        #expect(Motion.popupStartScale(reduceMotion: true) == 1)
        #expect(Motion.popupAppear(reduceMotion: false) == .easeOut(duration: Timing.popupAppear))
        #expect(Motion.popupAppear(reduceMotion: true) == .easeOut(duration: Timing.crossFade))
        #expect(Motion.popupDismiss == .easeIn(duration: Timing.popupDismiss))
        #expect(Timing.popupAppear == 0.16)
        #expect(Timing.popupDismiss == 0.12)
    }

    /// The footer's key caps are the popups' own field keys, drawn with the menu glyphs of each language.
    @Test(arguments: ["en", "vi"])
    func footerKeyCaps(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let caps = PopupFooterHint.findFooter.map { $0.keyCapText(bundle: bundle, locale: locale) }
        #expect(caps == ["↑↓", "↩", "⌘↩", "esc"])
        #expect(PopupFooterHint.listFooter.map { $0.keyCapText(bundle: bundle, locale: locale) } == ["↑↓", "↩", "esc"])
    }

    @Test(arguments: [
        "popup.footer.navigate", "popup.footer.open", "popup.footer.openKeep", "popup.footer.close",
    ])
    func footerStringsAreTranslated(key: String) throws {
        let english = try LocalizationBundle.bundle(for: "en").localizedString(forKey: key, value: nil, table: "Search")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
            .localizedString(forKey: key, value: nil, table: "Search")
        #expect(english != key)
        #expect(vietnamese != key)
        #expect(english != vietnamese)
    }

    @Test func escapeKeyHasAKeyCapText() throws {
        let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])
        #expect(try escape.displayText(bundle: LocalizationBundle.bundle(for: "en")) == "esc")
    }
}
