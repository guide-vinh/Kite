import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Fable M3 (review of piece A): the native Settings toolbar drew the selected tab's label invisible (white on a white
/// segment; render `fg-C/before/settings-appearance-vi-light.png`: "Chung | [blank] | Terminal"). Piece D draws the
/// tabs as chips on the shell: the selected one is a raised `ChipFill` chip with a `Label` label and an `AccentColor`
/// glyph. The label reaches 4.5:1 (High Contrast 7:1) in every theme, light and dark, in the tokens and in the
/// rendered pixels.
@MainActor
struct SettingsTabBarTests {
    /// The Settings window's width: the whole row of chips (six since the step 50 Shell tab) fits it.
    private static let size = NSSize(width: Layout.settingsWindowWidth.base, height: Layout.settingsTabBarHeight.base)

    @Test func selectedTabIsARaisedChipWithALabel() {
        #expect(SettingsTabStyle(isSelected: true) == .selected)
        #expect(SettingsTabStyle.selected.foreground == .label)
        #expect(SettingsTabStyle.selected.glyph == .accentColor)
        #expect(SettingsTabStyle.selected.chipState(isHovered: false, isPressed: false) == .selected)
        #expect(SettingsTabStyle.selected.chipState(isHovered: false, isPressed: true) == .pressed)
        #expect(SettingsTabStyle.unselected.foreground == .secondaryLabel)
        #expect(SettingsTabStyle.unselected.glyph == .secondaryLabel)
        #expect(SettingsTabStyle.unselected.chipState(isHovered: false, isPressed: false) == .rest)
        #expect(SettingsTabStyle.unselected.chipState(isHovered: true, isPressed: false) == .hover)
        #expect(SettingsTab.allCases.map(\.symbolName) == [
            SymbolName.settingsGeneral, SymbolName.settingsEditor, SymbolName.settingsAppearance,
            SymbolName.settingsTerminal, SymbolName.settingsShell, SymbolName.settingsKeymap,
        ])
        #expect(SymbolName.settingsGeneral == "slider.horizontal.3")
        #expect(Set(SettingsTab.allCases.map(\.symbolName)).count == SettingsTab.allCases.count, "one glyph per tab")
        for tab in SettingsTab.allCases {
            #expect(NSImage(systemSymbolName: tab.symbolName, accessibilityDescription: nil) != nil, "\(tab)")
        }
    }

    @Test func tabChipsFollowTheSpec() {
        #expect(Layout.settingsTabHeight.base == 44)
        #expect(Layout.settingsTabBarHeight.base == 52)
        #expect(Layout.settingsWindowWidth.base == 680)
        #expect(Layout.settingsContentHeight.base == 600)
    }

    /// Only Extra Large leaves the scaled height (user decision 2026-11-09). The window adds the 32 pt title bar above
    /// the tab bar (2026-11-19).
    @Test func windowHeightPerTextSize() {
        #expect(UITextSize.allCases.map { Layout.settingsContentHeight(at: $0.scale) } == [540, 600, 690, 794])
        #expect(UITextSize.allCases.map { Layout.settingsWindowHeight(at: $0.scale) } == [572, 632, 722, 826])
    }

    @Test(arguments: ContrastScope.all)
    func selectedLabelContrastInTheTokens(scope: ContrastScope) throws {
        let ratio = try WCAGContrast.ratio(
            foreground: UIContrastBackdrops.asset(.label, scope),
            layers: [
                UIContrastBackdrops.asset(SettingsTabStyle.surface, scope),
                UIContrastBackdrops.asset(.chipFill, scope),
            ]
        )
        let threshold = scope.theme == .highContrast ? WCAGContrast.highContrastText : WCAGContrast.text
        #expect(ratio >= threshold, "\(scope): \(ratio)")
    }

    /// The unselected labels sit bare on the shell's glow (the top of the window).
    @Test(arguments: ContrastScope.all)
    func unselectedLabelContrastOnTheGlow(scope: ContrastScope) throws {
        let ratio = try WCAGContrast.ratio(
            foreground: UIContrastBackdrops.asset(.secondaryLabel, scope),
            layers: [UIContrastBackdrops.asset(.shellGlow, scope)]
        )
        let threshold = scope.theme == .highContrast ? WCAGContrast.highContrastText : WCAGContrast.text
        #expect(ratio >= threshold, "\(scope): \(ratio)")
    }

    /// The rendered selected tab (Appearance, the third), on the flat shell: its darkest-or-lightest pixel (the
    /// label's ink) against its plate reaches 4.5:1. Asserted on the flat path (Transparency off), as Fable asked.
    @Test(
        .tags(.rendering),
        .runsRendering,
        arguments: [ThemeID.kiteSky, .highContrast],
        [NSAppearance.Name.aqua, .darkAqua]
    )
    func renderedSelectedLabelIsReadable(theme: ThemeID, appearance: NSAppearance.Name) async throws {
        let palette = Palette(theme: theme)
        let bar = SettingsTabBar(selection: .constant(.appearance))
            .background { ShellGlassBackground() }
            .environment(\.palette, palette)
            .environment(\.usesTransparency, false)
            .environment(\.locale, Locale(identifier: "vi"))
        let window = HostingWindowFactory.makeWindow(with: bar, size: Self.size, appearance: appearance)
        defer { window.close() }
        _ = await Poll.until { PixelProbe.color(in: window, at: .zero) != nil }
        let bitmap = try #require(Self.bitmap(of: window))
        let scale = CGFloat(bitmap.pixelsWide) / Self.size.width
        let count = CGFloat(SettingsTab.allCases.count)
        let pitch = Layout.settingsTabWidth.base + Layout.settingsTabSpacing.base
        let tabsWidth = count * pitch - Layout.settingsTabSpacing.base
        let index = try CGFloat(#require(SettingsTab.allCases.firstIndex(of: .appearance)))
        let minX = (Self.size.width - tabsWidth) / 2 + index * pitch
        let minY = (Layout.settingsTabBarHeight.base - Layout.settingsTabHeight.base) / 2
        let plate = try #require(Self.pixel(bitmap, x: (minX + 4) * scale, y: (minY + 22) * scale))
        var best = 1.0
        // The label's half of the chip, inside its 1 pt edge (the edge is not the label's ink).
        let inset = 2 * Layout.chipEdgeWidth
        let labelTop = minY + Layout.settingsTabHeight.base / 2
        let bottom = minY + Layout.settingsTabHeight.base - inset
        let right = minX + Layout.settingsTabWidth.base - inset
        for pixelY in stride(from: Int(labelTop * scale), to: Int(bottom * scale), by: 1) {
            for pixelX in stride(from: Int((minX + inset) * scale), to: Int(right * scale), by: 1) {
                if let colour = Self.pixel(bitmap, x: CGFloat(pixelX), y: CGFloat(pixelY)) {
                    best = max(best, WCAGContrast.ratio(colour, plate))
                }
            }
        }
        #expect(best >= WCAGContrast.text, "\(theme) \(appearance.rawValue): label ink \(best):1 on its plate")
    }

    private static func bitmap(of window: NSWindow) -> NSBitmapImageRep? {
        guard let view = window.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap
    }

    private static func pixel(_ bitmap: NSBitmapImageRep, x: CGFloat, y: CGFloat) -> RGBA? {
        bitmap.colorAt(x: Int(x), y: Int(y))?.usingColorSpace(.sRGB).map {
            RGBA(red: Double($0.redComponent), green: Double($0.greenComponent), blue: Double($0.blueComponent))
        }
    }
}
