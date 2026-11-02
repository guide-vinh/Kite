import AppKit
@testable import Kite
import Testing

/// Direction A's surface hierarchy (ADR 0029), from the real asset colours in every theme, light and dark: the tab
/// strip, the sidebar and the terminal each sit one visible step off the editor (`ContentBackground`), and no surface
/// argues in temperature with the theme's tint. Mirrors `surfaces.py` (`themes.py`); fixed in the tokens, never by
/// lowering a minimum.
@MainActor
struct SurfaceHierarchyTests {
    /// Minimum contrast ratio between the surfaces (a separation, not text).
    static let tabStripSeparation = 1.06
    static let sidebarSeparation = 1.04
    static let terminalSeparation = 1.03
    /// Temperature rule: a surface whose chroma (max − min channel, 0–255) reaches this has a hue within
    /// `maximumHueDistance` degrees of the theme's `SidebarTint` hue.
    static let chromaFloor = 4
    static let maximumHueDistance = 30.0
    static let temperatureTokens: [ColorAssetName] = [
        .contentBackground, .cardBackground, .tabStripBackground, .terminalBackground, .sidebarTint,
        .heroTop, .heroBottom, .syntaxComment,
    ]
    /// Hue of direction A's comment colour (`#5D6C79` light / `#8E9AA4` dark, both ≈ 208°). A near-neutral tint
    /// (chroma above 0, below `chromaFloor`) has no meaningful hue, so its theme keeps A's comment and that hue.
    static let directionACommentHue = 208.0

    @Test(arguments: ContrastScope.all)
    func tabStripSidebarAndTerminalSeparateFromTheEditor(scope: ContrastScope) throws {
        let content = try UIContrastBackdrops.main(scope)
        let tabs = try UIContrastBackdrops.tabStrip(scope)
        let tabRatio = WCAGContrast.ratio(tabs, content)
        #expect(tabRatio >= Self.tabStripSeparation, "tab strip [\(scope)]: \(WCAGContrast.format(tabRatio))")
        // Light: the chrome is darker than the page; dark: lighter (direction A).
        let tabsLighter = WCAGContrast.relativeLuminance(tabs) > WCAGContrast.relativeLuminance(content)
        #expect(tabsLighter == scope.isDark, "tab strip side [\(scope)]")
        let sidebarRatio = try WCAGContrast.ratio(UIContrastBackdrops.sidebar(scope), content)
        #expect(sidebarRatio >= Self.sidebarSeparation, "sidebar [\(scope)]: \(WCAGContrast.format(sidebarRatio))")
        guard scope.theme != .highContrast else {
            return // High Contrast keeps terminal = content and separates by its hairline.
        }
        let terminal = try UIContrastBackdrops.terminal(scope)
        let terminalRatio = WCAGContrast.ratio(terminal, content)
        #expect(terminalRatio >= Self.terminalSeparation, "terminal [\(scope)]: \(WCAGContrast.format(terminalRatio))")
        #expect(
            WCAGContrast.relativeLuminance(terminal) < WCAGContrast.relativeLuminance(content),
            "terminal is not darker than the editor [\(scope)]"
        )
    }

    @Test(arguments: ContrastScope.all)
    func surfacesKeepTheTintsTemperature(scope: ContrastScope) throws {
        let tint = try UIContrastBackdrops.asset(.sidebarTint, scope)
        let tintIsNearNeutral = (1 ..< Self.chromaFloor).contains(Self.chroma(tint))
        for name in Self.temperatureTokens {
            let color = try UIContrastBackdrops.asset(name, scope)
            guard Self.chroma(color) >= Self.chromaFloor else {
                continue // A near-neutral has no temperature.
            }
            let followsA = name == .syntaxComment && tintIsNearNeutral
            let reference = followsA ? Self.directionACommentHue : Self.hue(tint)
            let distance = Self.hueDistance(Self.hue(color), reference)
            #expect(distance <= Self.maximumHueDistance, "\(name.rawValue) [\(scope)]: \(color) is \(distance)° off")
        }
    }

    /// Graphite's tint is near-neutral: its comment keeps A's cool hue instead of a lavender cast from the tint.
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func graphiteCommentKeepsDirectionACommentHue(appearance: NSAppearance.Name) throws {
        let scope = ContrastScope(theme: .graphite, appearance: appearance)
        let comment = try UIContrastBackdrops.asset(.syntaxComment, scope)
        #expect(Self.chroma(comment) >= Self.chromaFloor, "Graphite comment [\(scope)] lost its hue: \(comment)")
        let distance = Self.hueDistance(Self.hue(comment), Self.directionACommentHue)
        #expect(distance <= Self.maximumHueDistance, "Graphite comment [\(scope)]: \(comment) is \(distance)° off A")
    }

    @Test func hueHelpersMatchKnownColours() {
        #expect(Self.hueDistance(Self.hue(RGBA(hex: 0xFF0000)), 0) < 0.5)
        #expect(Self.hueDistance(Self.hue(RGBA(hex: 0x00FF00)), 120) < 0.5)
        #expect(Self.hueDistance(Self.hue(RGBA(hex: 0x0000FF)), 240) < 0.5)
        #expect(Self.hueDistance(Self.hue(RGBA(hex: 0xFFFDF9)), 40) < 0.5)
        #expect(Self.chroma(RGBA(hex: 0xFFFDF9)) == 6)
        #expect(Self.hueDistance(350, 10) == 20)
    }

    /// Max − min channel on the 0–255 grid.
    static func chroma(_ color: RGBA) -> Int {
        let channels = [color.red, color.green, color.blue].map { Int(($0 * 255).rounded()) }
        return (channels.max() ?? 0) - (channels.min() ?? 0)
    }

    /// HSV hue in degrees (0 for a neutral).
    static func hue(_ color: RGBA) -> Double {
        NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: 1).hueComponent * 360
    }

    static func hueDistance(_ first: Double, _ second: Double) -> Double {
        let distance = abs(first - second).truncatingRemainder(dividingBy: 360)
        return min(distance, 360 - distance)
    }
}
