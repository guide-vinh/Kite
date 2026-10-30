import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// One change of the shared settings model reaches the open sessions of every window's terminal panel (two
/// `TerminalTabsViewModel`s over one model = two windows): terminal theme (matching the app theme or a chosen one) and
/// terminal font. Sessions are never recreated.
@MainActor
struct TerminalLiveSettingsTests {
    private static func theme(_ id: ThemeID, dark: Bool = false) throws -> TerminalTheme {
        let appearance = try #require(NSAppearance(named: dark ? .darkAqua : .aqua))
        return KiteTheme.terminalTheme(for: id, appearance: appearance)
    }

    /// Two windows sharing `settings`, each with two open tabs, both drawn light.
    private func twoWindows(
        _ fixture: TerminalTestFixture,
        settings: AppearanceSettingsViewModel
    ) async -> [TerminalTabsViewModel] {
        var windows: [TerminalTabsViewModel] = []
        for _ in 0 ..< 2 {
            let viewModel = await fixture.makeActivatedViewModel(appearance: settings)
            viewModel.newTab()
            viewModel.applyAppearance(isDark: false)
            windows.append(viewModel)
        }
        return windows
    }

    @Test func appThemeChangeReachesEveryOpenSessionOfEveryWindow() async throws {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let windows = await twoWindows(fixture, settings: settings)
        let sessions = fixture.sessionProvider.sessions
        #expect(sessions.count == 4)
        let kiteSky = try Self.theme(.kiteSky)
        #expect(sessions.allSatisfy { $0.appliedThemes == [kiteSky] })

        settings.appTheme = .graphite

        let graphite = try Self.theme(.graphite)
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedThemes == [kiteSky, graphite] } })
        #expect(windows.allSatisfy { $0.terminalThemeID == .graphite })
        #expect(fixture.sessionProvider.sessions.count == 4) // Nothing recreated.
        windows[1].newTab()
        #expect(fixture.sessionProvider.configurations.last?.theme == graphite)
    }

    @Test func chosenTerminalThemeWinsOverTheAppTheme() async throws {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let windows = await twoWindows(fixture, settings: settings)
        let sessions = fixture.sessionProvider.sessions

        settings.terminalTheme = .theme(.dusk)
        let dusk = try Self.theme(.dusk)
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedThemes.last == dusk } })
        #expect(windows.allSatisfy { $0.terminalThemeID == .dusk })

        // The app theme changes, the terminal keeps Dusk: nothing new is applied. The font change after it is a
        // marker: once it arrived, the app theme change has been handled too.
        let themesBefore = sessions.map(\.appliedThemes.count)
        settings.appTheme = .fern
        settings.terminalFontSize = AppSettings.terminalFontSize.defaultValue + 1
        #expect(await Poll.until { sessions.allSatisfy { !$0.appliedFonts.isEmpty } })
        #expect(sessions.map(\.appliedThemes.count) == themesBefore)
        #expect(windows.allSatisfy { $0.terminalThemeID == .dusk })

        settings.terminalTheme = .matchAppTheme
        let fern = try Self.theme(.fern)
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedThemes.last == fern } })
    }

    @Test func themeChangeUsesThePanelsAppearance() async throws {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let viewModel = await fixture.makeActivatedViewModel(appearance: settings)
        viewModel.applyAppearance(isDark: true)
        settings.appTheme = .paper
        let session = try #require(fixture.sessionProvider.sessions.first)
        let paperDark = try Self.theme(.paper, dark: true)
        #expect(await Poll.until { session.appliedThemes.last == paperDark })
    }

    @Test func fontChangeReachesEveryOpenSessionOfEveryWindow() async throws {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let windows = await twoWindows(fixture, settings: settings)
        let sessions = fixture.sessionProvider.sessions

        settings.terminalFontName = "Menlo"
        let menlo = AppliedFont(name: "Menlo", size: AppSettings.terminalFontSize.defaultValue)
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedFonts.last == menlo } })

        settings.terminalFontSize = 18
        settings.terminalFontName = nil
        let system = AppliedFont(name: TerminalConfigurationFactory.systemMonospacedFontName(size: 18), size: 18)
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedFonts.last == system } })
        #expect(fixture.sessionProvider.sessions.count == 4)

        windows[0].newTab()
        let latest = try #require(fixture.sessionProvider.configurations.last)
        #expect(latest.fontName == system.name)
        #expect(latest.fontSize == 18)
    }

    @Test func unchangedFontIsNotReapplied() async {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let windows = await twoWindows(fixture, settings: settings)
        let sessions = fixture.sessionProvider.sessions

        settings.appTheme = .graphite
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedThemes.count == 2 } })
        let noFontApplied = sessions.allSatisfy(\.appliedFonts.isEmpty)
        #expect(noFontApplied)
        withExtendedLifetime(windows) {} // The panels stay open (a released view model stops observing).
    }

    @Test func closedWorkspaceStopsFollowingTheSettings() async {
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let windows = await twoWindows(fixture, settings: settings)
        let closedSessions = Array(fixture.sessionProvider.sessions.prefix(2))
        windows[0].terminateAll()

        settings.terminalFontName = "Menlo"
        let open = Array(fixture.sessionProvider.sessions.suffix(2))
        #expect(await Poll.until { open.allSatisfy { !$0.appliedFonts.isEmpty } })
        let closedGotNoFont = closedSessions.allSatisfy(\.appliedFonts.isEmpty)
        #expect(closedGotNoFont)
    }
}
