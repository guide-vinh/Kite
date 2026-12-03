import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The real wiring in a hosted window: switching the theme in the shared settings model re-renders the window's colours
/// in place, and the terminal's view stays the same object in the same container (nothing is recreated).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ThemeLiveSwitchTests {
    private static let size = NSSize(width: 600, height: 300)
    /// Inside the terminal content's bottom-left padding: the panel's surface, never the terminal view or the tabs.
    private static let surfacePoint = CGPoint(
        x: Layout.terminalContentHorizontalPadding / 2,
        y: size.height - Layout.terminalContentVerticalPadding / 2
    )

    private func surface(_ theme: ThemeID) throws -> RGBA {
        try AppearanceColorResolver.asset(.terminalBackground, theme: theme, in: .aqua)
    }

    private func surfaceShows(_ theme: ThemeID, in window: NSWindow) async throws -> Bool {
        let expected = try surface(theme)
        return await Poll.until {
            PixelProbe.matches(PixelProbe.color(in: window, at: Self.surfacePoint), expected)
        }
    }

    @Test func switchingThemesRepaintsWithoutRecreatingTheTerminalView() async throws {
        #expect(try surface(.kiteSky) != surface(.graphite))
        #expect(try surface(.graphite) != surface(.dusk))
        let fixture = TerminalTestFixture()
        let settings = fixture.makeAppearanceSettings()
        let viewModel = await fixture.makeActivatedViewModel(appearance: settings)
        let window = HostingWindowFactory.makeWindow(
            with: TerminalPanelView(viewModel: viewModel).appTheme(settings),
            size: Self.size,
            appearance: .aqua
        )
        defer { window.close() }
        #expect(try await surfaceShows(.kiteSky, in: window))
        let terminalView = try #require(viewModel.selectedTab?.hostedView)
        let container = try #require(terminalView.superview)
        #expect(terminalView.window === window)

        settings.appTheme = .graphite
        #expect(try await surfaceShows(.graphite, in: window))

        // A chosen terminal theme moves the surround with the terminal (no seam), the app theme stays.
        settings.terminalTheme = .theme(.dusk)
        #expect(try await surfaceShows(.dusk, in: window))

        #expect(viewModel.selectedTab?.hostedView === terminalView)
        #expect(terminalView.superview === container)
        #expect(terminalView.window === window)
        #expect(fixture.sessionProvider.sessions.count == 1)
        let session = try #require(fixture.sessionProvider.sessions.first)
        let duskLight = try KiteTheme.terminalTheme(for: .dusk, appearance: #require(NSAppearance(named: .aqua)))
        #expect(await Poll.until { session.appliedThemes.last == duskLight })
    }
}
