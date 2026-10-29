import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The panel's theme reaches new sessions (configuration) and open sessions (`apply(theme:)`) on appearance change.
@MainActor
struct TerminalThemeApplicationTests {
    private let light = KiteTheme.terminalTheme(for: .light)
    private let dark = KiteTheme.terminalTheme(for: .dark)

    @Test func themeForColorSchemeResolvesTheAssetsInThatAppearance() throws {
        let aqua = try #require(NSAppearance(named: .aqua))
        let darkAqua = try #require(NSAppearance(named: .darkAqua))
        #expect(light == KiteTheme.terminalTheme(for: aqua))
        #expect(dark == KiteTheme.terminalTheme(for: darkAqua))
        #expect(light != dark)
        #expect(light.background != dark.background)
        #expect(light.foreground != dark.foreground)
    }

    @Test func themeIsReadFromTheAssets() throws {
        #expect(try light.background == resolved(.terminalBackground, .aqua))
        #expect(try dark.background == resolved(.terminalBackground, .darkAqua))
        #expect(try dark.selection == resolved(.terminalSelection, .darkAqua))
        for (index, name) in ColorAssetName.terminalANSI.enumerated() {
            #expect(try light.ansi.colors[index] == resolved(name, .aqua), "\(name.rawValue)")
            #expect(try dark.ansi.colors[index] == resolved(name, .darkAqua), "\(name.rawValue)")
        }
    }

    @Test func newSessionsStartWithTheCurrentTheme() async throws {
        let fixture = TerminalTestFixture()
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel()
        viewModel.apply(theme: light)
        await viewModel.activate()
        let configuration = try #require(fixture.sessionProvider.configurations.first)
        #expect(configuration.theme == light)
    }

    @Test func appearanceChangeReappliesToEveryOpenSession() async throws {
        let fixture = TerminalTestFixture()
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        viewModel.newTab()
        viewModel.apply(theme: light)
        viewModel.apply(theme: dark)
        #expect(fixture.sessionProvider.sessions.count == 3)
        for session in fixture.sessionProvider.sessions {
            #expect(session.appliedThemes == [light, dark])
        }
        viewModel.newTab()
        let latest = try #require(fixture.sessionProvider.configurations.last)
        #expect(latest.theme == dark)
    }

    @Test func applyingTheSameThemeTwiceDoesNothing() async {
        let fixture = TerminalTestFixture()
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.apply(theme: dark)
        viewModel.apply(theme: dark)
        #expect(fixture.sessionProvider.sessions.first?.appliedThemes == [dark])
    }

    @Test func terminalSurfaceIsTheThemeBackground() throws {
        let surface = KiteTheme.nsColor(.terminalBackground)
        #expect(try resolved(surface, .aqua) == light.background)
        #expect(try resolved(surface, .darkAqua) == dark.background)
    }

    private func resolved(_ name: ColorAssetName, _ appearance: NSAppearance.Name) throws -> TerminalColor {
        try resolved(KiteTheme.nsColor(name), appearance)
    }

    private func resolved(_ color: NSColor, _ name: NSAppearance.Name) throws -> TerminalColor {
        let rgba = try AppearanceColorResolver.resolve(color, in: name)
        let steps = 255.0
        return TerminalColor(
            red: (rgba.red * steps).rounded() / steps,
            green: (rgba.green * steps).rounded() / steps,
            blue: (rgba.blue * steps).rounded() / steps,
            alpha: rgba.alpha
        )
    }
}
