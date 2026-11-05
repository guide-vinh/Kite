import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Colours of a Kite session (T10 fix round A-1 and `apply(theme:)`): without a theme the system text colours and
/// no ANSI entries, so SGR 31 draws in the foreground until a theme arrives; OSC 10/11/12 reports follow the theme.
@MainActor
struct KiteSessionColorTests {
    private static let fullBlock = "\u{2588}"
    private static let foregroundQuery = "\u{1B}]10;?\u{07}"

    private static func unthemedSession(in directory: URL) throws -> KiteTerminalSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        try #require(configuration.theme == nil)
        return KiteSessionTestSupport.makeSession(configuration)
    }

    /// The colour at the centre of the first cell as the session's renderer draws its rows.
    private static func firstCellColor(of session: KiteTerminalSession) throws -> TerminalRGB {
        let view = session.gridView
        let canvas = try RenderTestSupport.draw(
            view.rows, columns: session.engine.gridSize.columns, renderer: view.renderer
        )
        let metrics = view.renderer.metrics
        return canvas.pixel(atPoint: CGPoint(x: metrics.cellWidth / 2, y: metrics.cellHeight / 2))
    }

    /// What the engine answers to an OSC 10 query now.
    private static func foregroundReport(of engine: TerminalEngine) -> [UInt8] {
        engine.feed(Array(foregroundQuery.utf8))
        return engine.takeReplies()
    }

    @Test func unthemedSessionDrawsSGR31InTheForegroundUntilAThemeIsApplied() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try Self.unthemedSession(in: directory)
        let system = session.gridView.renderer.colors
        // No ANSI entries were given: `TerminalPalette` fills all 16 with the foreground (its documented fallback).
        #expect(system.palette.ansi.allSatisfy { $0 == system.palette.foreground })
        #expect(system.palette.resolve(.indexed(1), role: .foreground) == system.palette.foreground)
        #expect(system.cursor == system.palette.foreground)
        #expect(system == KiteSystemTerminalColors.renderColors(for: NSAppearance.currentDrawing()))

        session.engine.feed(Array("\u{1B}[31m\(Self.fullBlock)".utf8))
        session.gridView.renderNextFrame()
        #expect(try Self.firstCellColor(of: session) == system.palette.foreground)

        let theme = try KiteSkyTheme.theme(.light)
        let red = TerminalRenderColors.rgb(theme.ansi.red)
        #expect(red != system.palette.foreground)
        session.apply(theme: theme)
        #expect(session.gridView.renderer.colors == TerminalRenderColors(theme: theme))
        #expect(try Self.firstCellColor(of: session) == red)
    }

    @Test func colourReportsFollowTheTheme() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try Self.unthemedSession(in: directory)
        let theme = try KiteSkyTheme.theme(.dark)
        let reference = TerminalEngine(columns: KiteTerminalDefaults.columns, rows: KiteTerminalDefaults.rows)
        reference.setReportColors(TerminalRenderColors(theme: theme).reportColors)

        let before = Self.foregroundReport(of: session.engine)
        session.apply(theme: theme)
        let after = Self.foregroundReport(of: session.engine)
        #expect(!after.isEmpty)
        #expect(after == Self.foregroundReport(of: reference))
        #expect(after != before)
    }

    /// Without a theme the system colours are resolved again when the view's appearance changes.
    @Test func unthemedSessionFollowsTheAppearance() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try Self.unthemedSession(in: directory)
        let light = try #require(NSAppearance(named: .aqua))
        let dark = try #require(NSAppearance(named: .darkAqua))
        let lightColors = KiteSystemTerminalColors.renderColors(for: light)
        let darkColors = KiteSystemTerminalColors.renderColors(for: dark)
        #expect(lightColors != darkColors)

        session.gridView.appearance = dark
        #expect(session.gridView.renderer.colors == darkColors)
        session.gridView.appearance = light
        #expect(session.gridView.renderer.colors == lightColors)

        // With a theme the appearance no longer changes the colours.
        let theme = try KiteSkyTheme.theme(.light)
        session.apply(theme: theme)
        session.gridView.appearance = dark
        #expect(session.gridView.renderer.colors == TerminalRenderColors(theme: theme))
    }

    /// Round 3: the theme's find bar card colours reach the view (and so the bar); a theme without them clears them.
    @Test func themeCarriesTheFindBarCardColours() throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try Self.unthemedSession(in: directory)
        #expect(session.gridView.findBarColors == nil)
        let base = try KiteSkyTheme.theme(.light)
        let themed = TerminalTheme(
            foreground: base.foreground, background: base.background, cursor: base.cursor,
            selection: base.selection, ansi: base.ansi, findBar: FindBarCardTests.colors
        )
        session.apply(theme: themed)
        #expect(session.gridView.findBarColors == FindBarCardTests.colors)
        session.apply(theme: base)
        #expect(session.gridView.findBarColors == nil)
    }

    /// Without a theme the selection is the system's selected-text background, which differs from the text
    /// background in both the light and the dark appearance, so a selection is visible either way.
    @Test func unthemedSelectionDiffersFromTheBackgroundInBothAppearances() throws {
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = try #require(NSAppearance(named: name))
            let colors = KiteSystemTerminalColors.renderColors(for: appearance)
            #expect(colors.selection != colors.palette.background, "appearance \(name.rawValue)")
        }
    }
}
