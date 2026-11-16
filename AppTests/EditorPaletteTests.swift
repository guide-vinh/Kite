import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// The editor palette mapping and its contrast guard (text ≥ 4.5:1, High Contrast 7:1, insertion point ≥ 3:1, in every
/// app theme, light and dark, on the background, the current-line band and the selection). A failure is fixed in the
/// theme tokens (`themes.py` → `make themes`), never by lowering the threshold.
@MainActor
struct EditorPaletteTests {
    /// Comments must read as clearly muted next to the code text: the luminance ratio between the comment color and
    /// the foreground is at least this in every theme and appearance.
    static let minimumCommentSeparation = 2.0
    /// Two colors whose contrast ratio is below this are the same color (8-bit rounding aside).
    static let sameColorRatio = 1.01

    @Test func everyEditorTextPairMeetsItsThresholdInEveryThemeLightAndDark() throws {
        #expect(ContrastScope.all.count == ThemeID.allCases.count * 2)
        for scope in ContrastScope.all {
            let ratios = try EditorContrastPairs.ratios(in: scope)
            let threshold = EditorContrastPairs.threshold(in: scope)
            #expect(ratios.count == 4 * (SyntaxTokenRole.allCases.count + 3))
            for (name, ratio) in ratios {
                #expect(ratio >= threshold, "\(name) [\(scope)]: \(WCAGContrast.format(ratio)) < \(threshold)")
            }
        }
    }

    @Test func insertionPointMeetsNonTextContrastInEveryThemeLightAndDark() throws {
        for scope in ContrastScope.all {
            let ratios = try EditorContrastPairs.insertionPointRatios(in: scope)
            #expect(ratios.count == 2)
            for (name, ratio) in ratios {
                #expect(
                    ratio >= EditorContrastPairs.insertionPointThreshold,
                    "\(name) [\(scope)]: \(WCAGContrast.format(ratio))"
                )
            }
        }
    }

    /// Each editor role is the app theme's asset named in the `EditorPaletteMapping` table.
    @Test func rolesComeFromTheAppThemesEditorTokens() throws {
        let expected: [(KeyPath<SyntaxPalette, TerminalColor>, ColorAssetName)] = [
            (\.background, .contentBackground), (\.gutterBackground, .contentBackground),
            (\.foreground, .label), (\.punctuation, .label), (\.lineNumberCurrent, .label),
            (\.lineNumber, .secondaryLabel), (\.currentLine, .accentSoft), (\.selection, .editorSelection),
            (\.insertionPoint, .accentColor), (\.keyword, .syntaxKeyword), (\.string, .syntaxString),
            (\.type, .syntaxType), (\.function, .syntaxFunction), (\.number, .syntaxNumber),
            (\.comment, .syntaxComment),
        ]
        for scope in ContrastScope.all {
            let palette = try EditorContrastPairs.palette(in: scope)
            for (role, name) in expected {
                let token = try AppearanceColorResolver.asset(name, theme: scope.theme, in: scope.appearance)
                let actual = AppearanceColorResolver.rgba(palette[keyPath: role])
                #expect(WCAGContrast.ratio(actual, token) < Self.sameColorRatio, "\(scope): \(name.rawValue)")
                #expect(abs(actual.alpha - token.alpha) < 0.01, "\(scope): \(name.rawValue) alpha")
            }
        }
    }

    /// The editor no longer reads the terminal theme: no syntax role is an ANSI slot, and the editor background is
    /// not the terminal background (High Contrast keeps terminal = content by design, ADR 0029).
    @Test func editorPaletteIsDecoupledFromTheTerminal() throws {
        for scope in ContrastScope.all {
            let resolved = try #require(NSAppearance(named: scope.appearance))
            let terminal = KiteTheme.terminalTheme(for: scope.theme, appearance: resolved)
            let palette = EditorPaletteMapping.palette(theme: scope.theme, appearance: resolved)
            for role in SyntaxTokenRole.allCases where role != .punctuation {
                #expect(!terminal.ansi.colors.contains(palette.color(for: role)), "\(scope): \(role) is an ANSI slot")
            }
            if scope.theme != .highContrast {
                #expect(palette.background != terminal.background, "\(scope)")
            }
        }
    }

    @Test func commentsUseTheSyntaxCommentTokenAndStandApartFromCode() throws {
        for scope in ContrastScope.all {
            let palette = try EditorContrastPairs.palette(in: scope)
            let comment = AppearanceColorResolver.rgba(palette.comment)
            let token = try AppearanceColorResolver.asset(.syntaxComment, theme: scope.theme, in: scope.appearance)
            #expect(
                WCAGContrast.ratio(comment, token) < Self.sameColorRatio,
                "\(scope): comment is not the SyntaxComment token"
            )
            #expect(palette.comment != palette.lineNumber, "\(scope)")
            let separation = WCAGContrast.ratio(comment, AppearanceColorResolver.rgba(palette.foreground))
            #expect(
                separation >= Self.minimumCommentSeparation,
                "\(scope): comment vs foreground \(WCAGContrast.format(separation))"
            )
        }
    }

    @Test func followsTheAppThemeNotTheDefault() throws {
        let dusk = EditorPaletteMapping.palette(theme: .dusk, colorScheme: .dark)
        let sky = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .dark)
        #expect(dusk != sky)
        let duskContent = try AppearanceColorResolver.asset(.contentBackground, theme: .dusk, in: .darkAqua)
        #expect(WCAGContrast.ratio(AppearanceColorResolver.rgba(dusk.background), duskContent) < Self.sameColorRatio)
        let duskComment = try AppearanceColorResolver.asset(.syntaxComment, theme: .dusk, in: .darkAqua)
        #expect(WCAGContrast.ratio(AppearanceColorResolver.rgba(dusk.comment), duskComment) < Self.sameColorRatio)
    }

    @Test func lightAndDarkDiffer() {
        for theme in ThemeID.allCases {
            let light = EditorPaletteMapping.palette(theme: theme, colorScheme: .light)
            #expect(light != EditorPaletteMapping.palette(theme: theme, colorScheme: .dark), "\(theme)")
        }
    }

    /// Opt-in (`KITE_SNAPSHOT_DIR`): the minimum editor pair and the comment separation per theme, for the report.
    @Test(.enabled(if: SnapshotRenderer.isRendering)) func writeMeasuredTable() throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        var lines = ["| Theme | Weakest editor pair | Ratio | Comment vs foreground |", "|---|---|---|---|"]
        for scope in ContrastScope.all {
            let ratios = try EditorContrastPairs.ratios(in: scope)
            let weakest = ratios.min { $0.ratio < $1.ratio }
            let palette = try EditorContrastPairs.palette(in: scope)
            let separation = WCAGContrast.ratio(
                AppearanceColorResolver.rgba(palette.comment),
                AppearanceColorResolver.rgba(palette.foreground)
            )
            lines.append(
                "| \(scope) | \(weakest?.name ?? "-") | \(WCAGContrast.format(weakest?.ratio ?? 0)) | "
                    + "\(WCAGContrast.format(separation)) |"
            )
        }
        try (lines.joined(separator: "\n") + "\n")
            .write(to: directory.appending(path: "ed-contrast-table.md"), atomically: true, encoding: .utf8)
    }
}
