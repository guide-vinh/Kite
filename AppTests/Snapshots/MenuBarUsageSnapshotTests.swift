import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`): the account usage in the menu bar. `usage-item-<locale>-<light|dark>.png`,
/// the status item in every usage and icon state; `usage-panel-<sample>-<locale>-<light|dark>.png`, the app's own
/// panel.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct MenuBarUsageSnapshotTests {
    private static let languages = ["en", "vi"]
    private static let margin: CGFloat = 24

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func statusItem() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for language in Self.languages {
            for (name, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let view = MenuBarUsageSheet(language: language)
                try await Self.render(
                    view,
                    name: "usage-item-\(language)",
                    appearance: (name, appearance),
                    in: directory
                )
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: AccountUsageSample.allCases)
    func panel(sample: AccountUsageSample) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let usage = await sample.viewModel(store: FakeSettingsStore())
        let sessions: MenuBarPanelSnapshotTests.State = switch sample {
        case .stale, .weekNearStale: .empty
        case .twoTools, .bothNear: .mixed
        default: .one
        }
        for language in Self.languages {
            for (name, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let fixture = MenuBarPanelFixture(state: sessions, usage: usage)
                let view = MenuBarSessionsView(viewModel: fixture.viewModel, actions: .none, appName: "Kite")
                    .padding(Self.margin)
                    .background { ShellGlassBackground() }
                    .appTheme(TextSizeSnapshotTests.theme(.medium))
                    .environment(\.locale, Locale(identifier: language))
                    .environment(\.timeZone, AccountUsageSample.timeZone)
                try await Self.render(
                    view, name: "usage-panel-\(sample.rawValue)-\(language)", appearance: (name, appearance),
                    in: directory
                )
            }
        }
    }

    private static func render(
        _ view: some View, name: String, appearance: (name: String, value: NSAppearance.Name), in directory: URL
    ) async throws {
        let window = SnapshotRenderer.window(
            with: view, appearance: appearance.value, size: NSHostingView(rootView: view).fittingSize
        )
        try await SnapshotRenderer.render(window, name: name, appearance: appearance.name, in: directory)
        window.close()
    }
}
