import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in step 11 evidence (`KITE_SNAPSHOT_DIR`, file `p-tabs-*.png`), light and dark: the terminal tab strip at the
/// default window width with a branch accessory ("main", "↑2 ↓1") for 1 tab, 3 tabs and 12 tabs (overflowing). The
/// New Tab "+" trails the last tab while the tabs fit, and is pinned before the branch accessory once they scroll.
/// Fake sessions only (no shell is started).
@MainActor
struct TerminalTabStripSnapshotTests {
    private static let tabCounts = [1, 3, 12]
    private static let rowGap: CGFloat = 12
    private static let size = NSSize(
        width: Layout.windowDefaultWidth,
        height: CGFloat(tabCounts.count) * (Layout.terminalTabBarHeight + rowGap) + rowGap
    )

    private static var branch: BranchAccessory? {
        BranchAccessory(state: .ready(GitStatusPresentation(
            status: GitStatusFactory.status(
                aheadBehind: GitAheadBehind(ahead: 2, behind: 1),
                root: SnapshotProject.root
            )
        )))
    }

    private func makeStrip(tabs count: Int) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = (1 ... count).map { FakeTerminalSession(title: "zsh — tab \($0)") }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(count, in: terminal)
        return terminal
    }

    @Test func tabStrips() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            var strips: [TerminalTabsViewModel] = []
            for count in Self.tabCounts {
                await strips.append(makeStrip(tabs: count))
            }
            #expect(strips.map(\.tabs.count) == Self.tabCounts)
            let content = VStack(spacing: Self.rowGap) {
                ForEach(Array(strips.enumerated()), id: \.offset) { _, strip in
                    TerminalTabBarView(viewModel: strip, branch: Self.branch)
                }
            }
            .padding(.vertical, Self.rowGap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.size)
            try await SnapshotRenderer.render(window, name: "p-tabs", appearance: appearanceName, in: directory)
            strips.forEach { $0.terminateAll() }
            window.close()
        }
    }
}
