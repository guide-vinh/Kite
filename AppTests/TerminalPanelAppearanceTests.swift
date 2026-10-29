import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The real `TerminalPanelView` wiring: hosted in a window, it gives sessions the theme of the window's appearance and
/// re-applies the other theme to every open tab when the appearance changes.
@MainActor
struct TerminalPanelAppearanceTests {
    private static let size = NSSize(width: 600, height: 300)

    @Test func panelAppliesTheWindowAppearanceToEveryTab() async throws {
        let light = KiteTheme.terminalTheme(for: .light)
        let dark = KiteTheme.terminalTheme(for: .dark)
        let fixture = TerminalTestFixture()
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        let window = HostingWindowFactory.makeWindow(
            with: TerminalPanelView(viewModel: viewModel, branch: nil), size: Self.size, appearance: .aqua
        )
        defer { window.close() }
        let sessions = fixture.sessionProvider.sessions
        #expect(sessions.count == 2)
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedThemes.last == light } })

        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView?.needsLayout = true
        window.layoutIfNeeded()
        #expect(await Poll.until { sessions.allSatisfy { $0.appliedThemes.last == dark } })

        viewModel.newTab()
        let latest = try #require(fixture.sessionProvider.configurations.last)
        #expect(latest.theme == dark)
    }
}
