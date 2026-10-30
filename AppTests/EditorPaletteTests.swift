import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// The editor palette mapping and its contrast guard (≥ 4.5:1 in every app theme, light and dark, on the background
/// and on the current-line band). A failure is fixed in the mapping or the theme tokens, never by lowering the
/// threshold.
@MainActor
struct EditorPaletteTests {
    /// Comments must read as clearly muted next to the code text: the luminance ratio between the comment color and
    /// the foreground is at least this in every theme and appearance.
    static let minimumCommentSeparation = 2.0
    /// Two colors whose contrast ratio is below this are the same color (8-bit rounding aside).
    static let sameColorRatio = 1.01

    @Test func everyEditorTextPairMeetsAAInEveryThemeLightAndDark() throws {
        #expect(ContrastScope.all.count == ThemeID.allCases.count * 2)
        for scope in ContrastScope.all {
            let ratios = try EditorContrastPairs.ratios(in: scope)
            #expect(ratios.count == 3 * (SyntaxTokenRole.allCases.count + 3))
            for (name, ratio) in ratios {
                #expect(
                    ratio >= EditorContrastPairs.threshold,
                    "\(name) [\(scope)]: \(WCAGContrast.format(ratio)) < \(EditorContrastPairs.threshold)"
                )
            }
        }
    }

    @Test func rolesComeFromTheAppThemesTerminalSlots() throws {
        for scope in ContrastScope.all {
            let resolved = try #require(NSAppearance(named: scope.appearance))
            let terminal = KiteTheme.terminalTheme(for: scope.theme, appearance: resolved)
            let palette = EditorPaletteMapping.palette(theme: scope.theme, appearance: resolved)
            #expect(palette.background == terminal.background, "\(scope)")
            #expect(palette.foreground == terminal.foreground, "\(scope)")
            #expect(palette.selection == terminal.selection, "\(scope)")
            #expect(palette.insertionPoint == terminal.cursor, "\(scope)")
            #expect(palette.gutterBackground == terminal.background, "\(scope)")
            #expect(palette.keyword == terminal.ansi.magenta, "\(scope)")
            #expect(palette.string == terminal.ansi.green, "\(scope)")
            #expect(palette.number == terminal.ansi.yellow, "\(scope)")
            #expect(palette.type == terminal.ansi.cyan, "\(scope)")
            #expect(palette.function == terminal.ansi.blue, "\(scope)")
            #expect(palette.punctuation == terminal.foreground, "\(scope)")
            #expect(palette.lineNumberCurrent == terminal.foreground, "\(scope)")
        }
    }

    @Test func commentsUseTheEditorCommentTokenAndStandApartFromCode() throws {
        for scope in ContrastScope.all {
            let palette = try EditorContrastPairs.palette(in: scope)
            let comment = AppearanceColorResolver.rgba(palette.comment)
            let token = try AppearanceColorResolver.asset(.editorComment, theme: scope.theme, in: scope.appearance)
            #expect(
                WCAGContrast.ratio(comment, token) < Self.sameColorRatio,
                "\(scope): comment is not the EditorComment token"
            )
            #expect(palette.comment != palette.lineNumber, "\(scope)")
            let separation = WCAGContrast.ratio(comment, AppearanceColorResolver.rgba(palette.foreground))
            #expect(
                separation >= Self.minimumCommentSeparation,
                "\(scope): comment vs foreground \(WCAGContrast.format(separation))"
            )
        }
    }

    @Test func followsTheAppThemeNotTheDefault() {
        let dusk = EditorPaletteMapping.palette(theme: .dusk, colorScheme: .dark)
        let sky = EditorPaletteMapping.palette(theme: .kiteSky, colorScheme: .dark)
        #expect(dusk != sky)
        #expect(dusk.background == KiteTheme.terminalTheme(for: .dusk, colorScheme: .dark).background)
        #expect(dusk.keyword == KiteTheme.terminalTheme(for: .dusk, colorScheme: .dark).ansi.magenta)
    }

    @Test func anyTerminalColorsFeedTheMapping() throws {
        let appearance = try #require(NSAppearance(named: .aqua))
        let base = KiteTheme.terminalTheme(for: .kiteSky, appearance: appearance)
        let custom = TerminalTheme(
            foreground: TerminalColor(rgb: 0x101010),
            background: TerminalColor(rgb: 0xFAFAFA),
            cursor: TerminalColor(rgb: 0x0000FF),
            selection: TerminalColor(rgb: 0x0000FF, alpha: 0.2),
            ansi: base.ansi
        )
        let palette = EditorPaletteMapping.palette(terminal: custom, theme: .kiteSky, appearance: appearance)
        #expect(palette.background == TerminalColor(rgb: 0xFAFAFA))
        #expect(palette.foreground == TerminalColor(rgb: 0x101010))
        #expect(palette.insertionPoint == TerminalColor(rgb: 0x0000FF))
    }

    @Test func lightAndDarkDiffer() {
        for theme in ThemeID.allCases {
            let light = EditorPaletteMapping.palette(theme: theme, colorScheme: .light)
            #expect(light != EditorPaletteMapping.palette(theme: theme, colorScheme: .dark), "\(theme)")
            #expect(light.background == KiteTheme.terminalTheme(for: theme, colorScheme: .light).background)
        }
    }

    /// Opt-in (`KITE_SNAPSHOT_DIR`): the minimum editor pair and the comment separation per theme, for the report.
    @Test func writeMeasuredTable() throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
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
