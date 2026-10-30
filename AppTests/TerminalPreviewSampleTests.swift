import AppKit
import CoreKit
@testable import Kite
import Testing

/// The Settings terminal preview draws each sample segment in the terminal palette slot it names, and every colour it
/// uses reads on the terminal background at the terminal threshold (7:1) in every theme × appearance.
@MainActor
struct TerminalPreviewSampleTests {
    private static let inks: [TerminalPreviewSample.Ink] = [
        .foreground, .red, .green, .yellow, .blue, .magenta, .cyan, .brightBlack,
    ]

    @Test func eachInkIsItsPaletteSlot() {
        let theme = KiteTheme.terminalTheme(for: .dusk, colorScheme: .light)
        let ansi = theme.ansi
        let expected = [
            theme.foreground, ansi.red, ansi.green, ansi.yellow, ansi.blue, ansi.magenta, ansi.cyan, ansi.brightBlack,
        ]
        #expect(Self.inks.map { TerminalPreviewSample.color(of: $0, in: theme) } == expected)
    }

    @Test func sampleUsesTheForegroundAndSeveralANSIColours() {
        let used = Set(TerminalPreviewSample.lines.flatMap { $0.map(\.ink) }.map { "\($0)" })
        #expect(used.contains("foreground"))
        #expect(used.count >= 5)
        #expect(TerminalPreviewSample.lines.count >= 3)
    }

    @Test(arguments: ContrastScope.all)
    func everyPreviewColourReadsOnTheTerminalBackground(scope: ContrastScope) throws {
        let appearance = try #require(NSAppearance(named: scope.appearance))
        let theme = KiteTheme.terminalTheme(for: scope.theme, appearance: appearance)
        let background = AppearanceColorResolver.rgba(theme.background)
        for segment in TerminalPreviewSample.lines.joined() {
            let ink = AppearanceColorResolver.rgba(TerminalPreviewSample.color(of: segment.ink, in: theme))
            let ratio = WCAGContrast.ratio(foreground: ink, layers: [background])
            #expect(ratio >= WCAGContrast.terminalDefault, "\(segment.ink) [\(scope)]: \(ratio)")
        }
    }
}
