import AppKit
@testable import Kite

/// The Floating Glass pairs (`docs/design/floating-glass/spec.md` §11, mirrored from `docs/design/themes/shell.py`
/// `shell_pairs`), on the real asset colours: text, the accent and the M letter on the glass surfaces (flat shell,
/// glow, hover / pressed plates, and the material flattened over a white and a black desktop outside High Contrast),
/// then the chips, the panels and their marks. Text pairs are held to 4.5:1 (High Contrast 7:1), non-text to 3:1.
@MainActor
enum FloatingGlassContrastPairs {
    typealias Surface = UIContrastBackdrops

    /// A glass surface: its name and its layers (bottom first) in a scope; nil where it does not exist (the
    /// material in High Contrast).
    struct GlassSurface {
        let name: String
        /// Whether it is a hover or pressed plate (AccentText never sits on one: informational there).
        let isPlate: Bool
        let layers: @MainActor (ContrastScope) throws -> [RGBA]?
    }

    static func layers(_ names: ColorAssetName...) -> @MainActor (ContrastScope) throws -> [RGBA]? {
        { scope in try names.map { try Surface.asset($0, scope) } }
    }

    static var surfaces: [GlassSurface] {
        [
            GlassSurface(name: "shell", isPlate: false, layers: layers(.shellBackground)),
            GlassSurface(name: "shell glow", isPlate: false, layers: layers(.shellGlow)),
            GlassSurface(name: "shell+hover", isPlate: true, layers: layers(.shellBackground, .hoverFill)),
            GlassSurface(name: "shell+pressed", isPlate: true, layers: layers(.shellBackground, .pressedFill)),
            GlassSurface(name: "glow+hover", isPlate: true, layers: layers(.shellGlow, .hoverFill)),
            GlassSurface(name: "material over white", isPlate: false) { try material(over: 0xFFFFFF, $0) },
            GlassSurface(name: "material over black", isPlate: false) { try material(over: 0x000000, $0) },
        ]
    }

    /// The shell material (`UIContrastBackdrops.material`'s approximation) with the tint, over a desktop colour;
    /// nil in High Contrast (no material is created there).
    static func material(over desktop: UInt32, _ scope: ContrastScope) throws -> [RGBA]? {
        guard scope.theme != .highContrast else {
            return nil
        }
        let material = scope.isDark ? RGBA(hex: 0x262628, alpha: 0.9) : RGBA(hex: 0xF2F1F4, alpha: 0.9)
        var tint = try Surface.asset(.sidebarTint, scope)
        tint.alpha *= Palette.sidebarTintOpacity
        return [RGBA(hex: desktop), material, tint]
    }

    /// One measured pair: name, whether it is text, and its foreground and layers (nil: not drawn in the scope).
    struct Pair {
        let name: String
        let isText: Bool
        let colors: @MainActor (ContrastScope) throws -> (RGBA, [RGBA])?

        func threshold(in scope: ContrastScope) -> Double {
            guard isText else {
                return WCAGContrast.nonText
            }
            return scope.theme == .highContrast ? WCAGContrast.highContrastText : WCAGContrast.text
        }
    }

    static var all: [Pair] {
        glassPairs + fixedPairs
    }

    /// The status letters drawn bare on the glass (piece C; the conflict letter keeps its plate).
    static var bareLetters: [GitChangeStatus] {
        GitChangeStatus.allCases.filter { $0.letterPlateAsset == nil }
    }

    /// Label, Secondary, AccentText (not on plates), Accent, every bare status letter and the code file tint on every
    /// glass surface.
    static var glassPairs: [Pair] {
        var foregrounds: [(name: String, asset: ColorAssetName, isText: Bool, onPlates: Bool)] = [
            ("Label", .label, true, true), ("Secondary", .secondaryLabel, true, true),
            ("AccentText", .accentText, true, false), ("Accent", .accentColor, false, true),
            ("Code file tint", FileSymbolTint.code.asset, false, true),
        ]
        foregrounds += bareLetters.map { ("\($0.badgeLetter) letter", $0.badgeTextAsset, true, true) }
        return surfaces.flatMap { surface in
            foregrounds.filter { !surface.isPlate || $0.onPlates }.map { foreground in
                Pair(name: "\(foreground.name) on \(surface.name)", isText: foreground.isText) { scope in
                    try surface.layers(scope).map { try (Surface.asset(foreground.asset, scope), $0) }
                }
            }
        }
    }

    private static func pair(_ name: String, text: Bool, _ fg: ColorAssetName, _ bgs: ColorAssetName...) -> Pair {
        Pair(name: name, isText: text) { scope in
            try (Surface.asset(fg, scope), bgs.map { try Surface.asset($0, scope) })
        }
    }

    /// Chips, panels and marks (spec §11's list after the glass surfaces).
    static var fixedPairs: [Pair] {
        [
            pair("AccentText on the branch chip", text: true, .accentText, .shellBackground, .accentSoft),
            pair("Label on chip", text: true, .label, .chipFill),
            pair("Secondary on chip", text: true, .secondaryLabel, .chipFill),
            pair("AccentText on chip", text: true, .accentText, .chipFill),
            pair("Accent on chip", text: false, .accentColor, .chipFill),
            pair("Claude badge on chip", text: false, .claudeBadge, .chipFill),
            pair("Code file tint on chip", text: false, FileSymbolTint.code.asset, .chipFill),
            pair(
                "Secondary on terminal pill hover (TabStripBackground)", text: true,
                .secondaryLabel, .terminalBackground, .tabStripBackground
            ),
            pair("Label on terminal panel", text: true, .label, .terminalBackground),
            pair("Label on chip+hover", text: true, .label, .chipFill, .hoverFill),
            pair("Secondary on chip+hover", text: true, .secondaryLabel, .chipFill, .hoverFill),
            pair("Secondary on tab band+hover", text: true, .secondaryLabel, .tabStripBackground, .hoverFill),
            pair("Label on SelectionUnfocused", text: true, .label, .shellBackground, .selectionUnfocused),
            pair("SunText on SunFill over shell", text: true, .sunText, .shellBackground, .sunFill),
            pair("Focus ring on editor panel", text: false, .accentColor, .contentBackground),
            pair("Focus ring on terminal panel", text: false, .accentColor, .terminalBackground),
            pair("Running dot on terminal panel", text: false, .runningIndicator, .terminalBackground),
            pair("Running dot on chip", text: false, .runningIndicator, .chipFill),
            pair("Claude badge on terminal panel", text: false, .claudeBadge, .terminalBackground),
            pair("Claude badge on shell", text: false, .claudeBadge, .shellBackground),
            pair("Dirty dot on tab band", text: false, .railDirty, .tabStripBackground),
            pair("Secondary on segmented track", text: true, .secondaryLabel, .cardBackground, .tabStripBackground),
            pair("Focus ring on Settings group box", text: false, .accentColor, .cardBackground),
        ]
    }
}
