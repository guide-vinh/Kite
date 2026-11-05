import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Fable M3 (review of piece A): the native Settings toolbar drew the selected tab's label invisible (white on a white
/// segment; render `fg-C/before/settings-appearance-vi-light.png`: "Chung | [blank] | Terminal"). The interim tab bar
/// draws the selected tab as `Label` on `AccentSoft`: at least 4.5:1 (High Contrast 7:1) in every theme, light and
/// dark, in the tokens and in the rendered pixels.
@MainActor
struct SettingsTabBarTests {
    private static let size = NSSize(width: 400, height: Layout.settingsTabBarHeight)

    @Test func selectedTabIsLabelOnAccentSoft() {
        #expect(SettingsTabStyle(isSelected: true) == .selected)
        #expect(SettingsTabStyle.selected.foreground == .label)
        #expect(SettingsTabStyle.selected.plate == .accentSoft)
        #expect(SettingsTabStyle.unselected.foreground == .secondaryLabel)
        #expect(SettingsTabStyle.unselected.plate == nil)
        #expect(SettingsTab.allCases.map(\.symbolName) == [
            SymbolName.settingsGeneral, SymbolName.settingsAppearance, SymbolName.settingsTerminal,
        ])
    }

    @Test(arguments: ContrastScope.all)
    func selectedLabelContrastInTheTokens(scope: ContrastScope) throws {
        let ratio = try WCAGContrast.ratio(
            foreground: UIContrastBackdrops.asset(.label, scope),
            layers: [
                UIContrastBackdrops.asset(SettingsTabStyle.surface, scope),
                UIContrastBackdrops.asset(.accentSoft, scope),
            ]
        )
        let threshold = scope.theme == .highContrast ? WCAGContrast.highContrastText : WCAGContrast.text
        #expect(ratio >= threshold, "\(scope): \(ratio)")
    }

    /// The rendered selected tab (Appearance, the middle one): its darkest-or-lightest pixel (the label's ink)
    /// against its plate reaches 4.5:1. Settings is flat (no glass), so pixels are meaningful here.
    @Test(arguments: [ThemeID.kiteSky, .highContrast], [NSAppearance.Name.aqua, .darkAqua])
    func renderedSelectedLabelIsReadable(theme: ThemeID, appearance: NSAppearance.Name) async throws {
        let palette = Palette(theme: theme)
        let bar = SettingsTabBar(selection: .constant(.appearance))
            .environment(\.palette, palette)
            .environment(\.locale, Locale(identifier: "vi"))
        let window = HostingWindowFactory.makeWindow(with: bar, size: Self.size, appearance: appearance)
        defer { window.close() }
        _ = await Poll.until { PixelProbe.color(in: window, at: .zero) != nil }
        let bitmap = try #require(Self.bitmap(of: window))
        let scale = CGFloat(bitmap.pixelsWide) / Self.size.width
        let tabsWidth = 3 * Layout.settingsTabWidth + 2 * Layout.settingsTabSpacing
        let minX = (Self.size.width - tabsWidth) / 2 + Layout.settingsTabWidth + Layout.settingsTabSpacing
        let minY = (Layout.settingsTabBarHeight - Layout.settingsTabHeight) / 2
        let plate = try #require(Self.pixel(bitmap, x: (minX + 4) * scale, y: (minY + 22) * scale))
        var best = 1.0
        for pixelY in stride(from: Int(minY * scale), to: Int((minY + Layout.settingsTabHeight) * scale), by: 1) {
            for pixelX in stride(from: Int(minX * scale), to: Int((minX + Layout.settingsTabWidth) * scale), by: 1) {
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
