import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Every asset color name in `ColorAssetName` exists in the app's asset catalog, in every theme, with a light and a
/// dark value: themed tokens in each theme's namespace, shared tokens at the root (ADR 0024).
@MainActor
struct PaletteTests {
    /// The shared tokens High Contrast overrides inside its namespace (`scripts/generate-theme-assets.py` output:
    /// its stronger status letters and conflicted badge, `badge_set` in `themes.py`; piece C: the running dot, which
    /// reaches 3:1 on High Contrast's ink pressed plate).
    private static let highContrastOverrides: Set<ColorAssetName> = [
        .statusAddedText, .statusConflictedBadge, .statusCopiedText, .statusDeletedText, .statusModifiedText,
        .statusRenamedText, .statusTypeChangedText, .statusUntrackedText, .runningIndicator,
    ]

    private static let themedTokens = ColorAssetName.allCases.filter(\.isThemed)
    private static let sharedTokens = ColorAssetName.allCases.filter { !$0.isThemed }

    @Test(arguments: ThemeID.allCases)
    func everyThemedTokenResolvesInTheThemeNamespace(theme: ThemeID) throws {
        for name in Self.themedTokens {
            let asset = KiteTheme.namespacedAssetName(name, theme: theme)
            let color = try #require(NSColor(named: asset), "missing color asset \(asset)")
            #expect(try resolvedComponents(of: color, appearance: .aqua).count == 4)
            #expect(try resolvedComponents(of: color, appearance: .darkAqua).count == 4)
            #expect(KiteTheme.assetNames(name, theme: theme) == [asset])
        }
    }

    @Test(arguments: ColorAssetName.allCases)
    func everyTokenResolvesThroughKiteThemeInEveryTheme(name: ColorAssetName) throws {
        for theme in ThemeID.allCases {
            #expect(try resolvedComponents(of: KiteTheme.nsColor(name, theme: theme), appearance: .aqua).count == 4)
            #expect(try resolvedComponents(of: KiteTheme.nsColor(name, theme: theme), appearance: .darkAqua).count == 4)
        }
    }

    @Test func everySharedTokenIsAtTheRoot() throws {
        for name in Self.sharedTokens {
            let color = try #require(NSColor(named: name.rawValue), "missing root color asset \(name.rawValue)")
            #expect(try resolvedComponents(of: color, appearance: .aqua).count == 4)
            #expect(try resolvedComponents(of: color, appearance: .darkAqua).count == 4)
        }
    }

    /// Themed tokens moved into `Themes/KiteSky/`; only the global accent stays at the root (`project.yml`).
    @Test func noThemedTokenIsAtTheRootExceptTheGlobalAccent() {
        for name in Self.themedTokens {
            #expect((NSColor(named: name.rawValue) != nil) == (name == .accentColor), "root \(name.rawValue)")
        }
    }

    @Test func theRootAccentIsKiteSkyAccent() throws {
        let root = try #require(NSColor(named: ColorAssetName.accentColor.rawValue))
        let kiteSky = KiteTheme.nsColor(.accentColor, theme: .kiteSky)
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            #expect(try resolvedComponents(of: root, appearance: appearance)
                == resolvedComponents(of: kiteSky, appearance: appearance))
        }
    }

    /// The overrides of shared tokens are exactly High Contrast's, and they differ from the shared value.
    @Test func sharedOverridesAreExactlyHighContrastsBadgeColors() throws {
        for theme in ThemeID.allCases {
            for name in Self.sharedTokens {
                let override = NSColor(named: KiteTheme.namespacedAssetName(name, theme: theme))
                let expected = theme == .highContrast && Self.highContrastOverrides.contains(name)
                #expect((override != nil) == expected, "\(theme.rawValue)/\(name.rawValue)")
                if let override, let root = NSColor(named: name.rawValue) {
                    let differs = try [NSAppearance.Name.aqua, .darkAqua].contains { appearance in
                        try resolvedComponents(of: override, appearance: appearance)
                            != resolvedComponents(of: root, appearance: appearance)
                    }
                    #expect(differs, "\(theme.rawValue)/\(name.rawValue) equals the shared value")
                }
            }
        }
    }

    @Test func tokenCountsMatchTheThemeData() {
        // themes.json: 30 tokens (incl. six Syntax* and EditorSelection, ADR 0029) + 16 ANSI per theme; 18 `_shared`
        // tokens + ErrorBannerBorder (not themed data). Brief 28 adds 5 themed rail tokens and 7 themed avatar fills
        // (themed since fix round 2: High Contrast has darker fills). Brief 27 round 2 adds ShellBackground and
        // PanelShadow (`shell.py`); piece A the other nine Floating Glass tokens (spec §10) and the shared
        // StatusModifiedText (spec §15 Q5). Piece C removes RailBackground / RailHover / RailActive (the rail sits on
        // the glass) and adds ClaudeSparkle. Piece C fix round 1 removes the six status badge fills and
        // StatusBadgeOnSelection (the letters sit bare on the glass): 12 `_shared` + ErrorBannerBorder. Piece D removes
        // ClaudeSparkle (the sparkle is white in every theme). Step 29 adds the 13 git tokens (`git.py`), UX2-42 the
        // six conflict tokens.
        #expect(Self.themedTokens.count == 85)
        #expect(Self.sharedTokens.count == 13)
        #expect(ColorAssetName.allCases.count == 98)
        #expect(Set(ColorAssetName.allCases.map(\.rawValue)).count == ColorAssetName.allCases.count)
    }

    @Test func themeNamespacesAreDistinct() {
        #expect(Set(ThemeID.allCases.map(\.assetNamespace)).count == ThemeID.allCases.count)
    }

    @Test func terminalANSIListsTheSixteenSlotsInOrder() {
        #expect(ColorAssetName.terminalANSI.count == 16)
        let expected = (0 ..< 16).map { String(format: "TerminalANSI%02d", $0) }
        #expect(ColorAssetName.terminalANSI.map(\.rawValue) == expected)
    }

    @Test func kiteLightAndDarkTerminalBackgroundsDiffer() {
        let light = KiteTheme.terminalTheme(for: .light)
        let dark = KiteTheme.terminalTheme(for: .dark)
        #expect(light.background != dark.background)
        #expect(light != dark)
    }

    /// The lookups without a theme are the default theme's (Kite Sky until Round B wires the setting).
    @Test func lookupsWithoutAThemeUseTheDefaultTheme() throws {
        let theme = AppSettings.appTheme.defaultValue
        #expect(theme == .kiteSky)
        for name in ColorAssetName.allCases {
            for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                #expect(try resolvedComponents(of: KiteTheme.nsColor(name), appearance: appearance)
                    == resolvedComponents(of: KiteTheme.nsColor(name, theme: theme), appearance: appearance))
            }
        }
        let aqua = try #require(NSAppearance(named: .aqua))
        #expect(KiteTheme.terminalTheme(for: aqua) == KiteTheme.terminalTheme(for: theme, appearance: aqua))
    }

    @Test(arguments: [
        ColorAssetName.sunText,
        .errorBannerBackground,
        .terminalBackground,
        .terminalForeground,
        .label,
        .separator,
        .sidebarTint,
        .contentBackground,
        .cardBackground,
        .tabStripBackground,
        .selectionFill,
        .selectionUnfocused,
        .accentText,
        .accentSoft,
        .sunFill,
        .heroTop,
        .heroBottom,
    ])
    func assetColorHasDistinctDarkValueInEveryTheme(name: ColorAssetName) throws {
        for theme in ThemeID.allCases {
            let color = KiteTheme.nsColor(name, theme: theme)
            let light = try resolvedComponents(of: color, appearance: .aqua)
            let dark = try resolvedComponents(of: color, appearance: .darkAqua)
            #expect(light != dark, "\(theme.rawValue)/\(name.rawValue)")
        }
    }

    @Test func conflictedBadgeLetterIsWhiteInBothAppearances() throws {
        for theme in ThemeID.allCases {
            let color = KiteTheme.nsColor(.statusConflictedText, theme: theme)
            #expect(try resolvedComponents(of: color, appearance: .aqua) == [1, 1, 1, 1])
            #expect(try resolvedComponents(of: color, appearance: .darkAqua) == [1, 1, 1, 1])
        }
    }

    /// The Welcome glow centre is the theme's accent asset at the light / dark glow opacity (stronger in dark).
    @Test(arguments: ThemeID.allCases, [NSAppearance.Name.aqua, .darkAqua])
    func heroGlowCentreIsTheAccentAtTheAppearanceOpacity(theme: ThemeID, appearance: NSAppearance.Name) throws {
        let opacity = KiteTheme.heroGlowOpacity(isDark: appearance == .darkAqua)
        #expect(opacity == (appearance == .darkAqua ? Layout.welcomeGlowOpacityDark : Layout.welcomeGlowOpacity))
        let accent = try resolvedComponents(of: KiteTheme.nsColor(.accentColor, theme: theme), appearance: appearance)
        let glow = try resolvedComponents(of: NSColor(KiteTheme.heroGlowCentre(theme: theme)), appearance: appearance)
        let tolerance = 0.002
        #expect(zip(glow.prefix(3), accent.prefix(3)).allSatisfy { abs($0 - $1) <= tolerance })
        #expect(abs(glow[3] - accent[3] * opacity) <= tolerance)
    }

    @Test func heroGlowIsStrongerInDark() {
        #expect(Layout.welcomeGlowOpacityDark > Layout.welcomeGlowOpacity)
    }

    private func resolvedComponents(of color: NSColor, appearance name: NSAppearance.Name) throws -> [Double] {
        let appearance = try #require(NSAppearance(named: name))
        var components: [Double] = []
        appearance.performAsCurrentDrawingAppearance {
            if let srgb = color.usingColorSpace(.sRGB) {
                let precision = 1000.0
                components = [srgb.redComponent, srgb.greenComponent, srgb.blueComponent, srgb.alphaComponent]
                    .map { ($0 * precision).rounded() / precision }
            }
        }
        #expect(components.count == 4)
        return components
    }
}
