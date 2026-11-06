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

    /// The footer's key caps are the popups' own field keys, drawn with the menu glyphs of each language. esc is not
    /// among them: its cap is in the field row (Floating Glass mock 08; step 31 fix round 1).
    @Test(arguments: ["en", "vi"])
    func footerKeyCaps(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let caps = PopupFooterHint.findFooter.map { $0.keyCapText(bundle: bundle, locale: locale) }
        #expect(caps == ["↑↓", "↩", "⌘↩"])
        #expect(PopupFooterHint.listFooter.map { $0.keyCapText(bundle: bundle, locale: locale) } == ["↑↓", "↩"])
    }

    /// No footer of the family names esc: Quick Open / Recent Files / Search Everywhere, Find in Files, and the
    /// project switcher for every selection.
    @Test func noFooterShowsEscTwice() {
        let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])
        var footers = [PopupFooterHint.listFooter, PopupFooterHint.findFooter]
        let recent = ProjectSwitcherRow(recent: RecentProjectItem(url: URL(filePath: "/a"), isAvailable: true))
        let missing = ProjectSwitcherRow(recent: RecentProjectItem(url: URL(filePath: "/b"), isAvailable: false))
        for row in [recent, missing, nil] {
            for isQueryEmpty in [true, false] {
                footers.append(PopupFooterHint.projectSwitcherFooter(for: row, isQueryEmpty: isQueryEmpty))
            }
        }
        for footer in footers {
            #expect(!footer.isEmpty)
            #expect(!footer.contains { $0.keys.contains(escape) }, "\(footer.map(\.keys))")
        }
    }

    @Test(arguments: [
        "popup.footer.navigate", "popup.footer.open", "popup.footer.openKeep",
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
