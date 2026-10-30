import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// The editor palette mapping and its contrast guard (≥ 4.5:1 in light and dark, on the background and on the
/// current-line band). A failure is fixed in the mapping, never by lowering the threshold.
@MainActor
struct EditorPaletteTests {
    @Test func everyEditorTextPairMeetsAAInLightAndDark() throws {
        for (appearanceName, appearance) in AppearanceColorResolver.appearances {
            let ratios = try EditorContrastPairs.ratios(in: appearance)
            #expect(ratios.count == 3 * (SyntaxTokenRole.allCases.count + 3))
            for (name, ratio) in ratios {
                #expect(
                    ratio >= EditorContrastPairs.threshold,
                    "\(name) [\(appearanceName)]: \(WCAGContrast.format(ratio)) < \(EditorContrastPairs.threshold)"
                )
            }
        }
    }

    @Test func rolesComeFromTheTerminalThemeSlots() throws {
        for (_, appearance) in AppearanceColorResolver.appearances {
            let resolved = try #require(NSAppearance(named: appearance))
            let theme = KiteTheme.terminalTheme(for: resolved)
            let palette = EditorPaletteMapping.palette(theme: theme, appearance: resolved)
            #expect(palette.background == theme.background)
            #expect(palette.foreground == theme.foreground)
            #expect(palette.selection == theme.selection)
            #expect(palette.insertionPoint == theme.cursor)
            #expect(palette.gutterBackground == theme.background)
            #expect(palette.keyword == theme.ansi.magenta)
            #expect(palette.string == theme.ansi.green)
            #expect(palette.number == theme.ansi.yellow)
            #expect(palette.type == theme.ansi.cyan)
            #expect(palette.function == theme.ansi.blue)
            #expect(palette.punctuation == theme.foreground)
            #expect(palette.lineNumberCurrent == theme.foreground)
        }
    }

    @Test func anyThemeFeedsTheMapping() throws {
        let appearance = try #require(NSAppearance(named: .aqua))
        let base = KiteTheme.terminalTheme(for: appearance)
        let custom = TerminalTheme(
            foreground: TerminalColor(rgb: 0x101010),
            background: TerminalColor(rgb: 0xFAFAFA),
            cursor: TerminalColor(rgb: 0x0000FF),
            selection: TerminalColor(rgb: 0x0000FF, alpha: 0.2),
            ansi: base.ansi
        )
        let palette = EditorPaletteMapping.palette(theme: custom, appearance: appearance)
        #expect(palette.background == TerminalColor(rgb: 0xFAFAFA))
        #expect(palette.foreground == TerminalColor(rgb: 0x101010))
        #expect(palette.insertionPoint == TerminalColor(rgb: 0x0000FF))
    }

    @Test func lightAndDarkDiffer() {
        #expect(EditorPaletteMapping.palette(for: .light) != EditorPaletteMapping.palette(for: .dark))
        #expect(EditorPaletteMapping.palette(for: .light).background == KiteTheme.terminalTheme(for: .light).background)
    }

    /// Opt-in (`KITE_SNAPSHOT_DIR`): the measured editor pairs for the report.
    @Test func writeMeasuredTable() throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let light = try EditorContrastPairs.ratios(in: .aqua)
        let dark = try EditorContrastPairs.ratios(in: .darkAqua)
        var lines = ["| Editor pair | Light | Dark |", "|---|---|---|"]
        for (index, pair) in light.enumerated() {
            lines
                .append(
                    "| \(pair.name) | \(WCAGContrast.format(pair.ratio)) | \(WCAGContrast.format(dark[index].ratio)) |"
                )
        }
        let minimum = "| Minimum | \(WCAGContrast.format(light.map(\.ratio).min() ?? 0)) | "
            + "\(WCAGContrast.format(dark.map(\.ratio).min() ?? 0)) |"
        lines.append(minimum)
        try (lines.joined(separator: "\n") + "\n")
            .write(to: directory.appending(path: "ed-contrast-table.md"), atomically: true, encoding: .utf8)
    }
}
