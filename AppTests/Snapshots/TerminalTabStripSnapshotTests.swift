import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, file `p-tabs-*.png`), light and dark: the terminal header's pills at the
/// default window width for 1 tab, 3 tabs and 12 tabs (overflowing). The New Tab "+" trails the last pill while the
/// pills fit, and is pinned at the header's trailing edge once they scroll.
/// Fake sessions only (no shell is started).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalTabStripSnapshotTests {
    private static let tabCounts = [1, 3, 12]
    private static let rowGap: CGFloat = 12
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    nonisolated static let languages = ["en", "vi"]
    /// The terminal header's width at the minimum window, Medium (measured in `mw-medium-min-vi`).
    private static let minimumHeaderWidth: CGFloat = 362
    private static let size = NSSize(
        width: Layout.windowDefaultWidth,
        height: CGFloat(tabCounts.count) * (Layout.terminalHeaderHeight.base + rowGap) + rowGap
    )

    private func makeStrip(tabs count: Int, title: String = "zsh — tab") async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = (1 ... count).map { FakeTerminalSession(title: "\(title) \($0)") }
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
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            var strips: [TerminalTabsViewModel] = []
            for count in Self.tabCounts {
                await strips.append(makeStrip(tabs: count))
            }
            #expect(strips.map(\.tabs.count) == Self.tabCounts)
            let content = VStack(spacing: Self.rowGap) {
                ForEach(Array(strips.enumerated()), id: \.offset) { _, strip in
                    TerminalTabBarView(viewModel: strip)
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

    /// Brief 42 Peer 6, `p-tabs-overflow-<size>-<en|vi>-<light|dark>.png`: seven pills at the minimum window's terminal
    /// header width (362 pt at Medium, scaled with the text size), Medium and Extra Large, English and longer
    /// Vietnamese titles; rows with the first, the middle and the last pill selected. Every visible pill is whole,
    /// and an edge past which pills are hidden fades.
    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalTabStripSnapshotTests.self)
            .pairs(TerminalTabStripSnapshotTests.sizes, TerminalTabStripSnapshotTests.languages)
    )
    func overflowAtTheMinimumWidth(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let count = 7
        // Numbered by `makeStrip` ("thư mục 1" …): a title short enough that each pill's number shows.
        let title = language == "vi" ? "zsh — thư mục" : "zsh — tab"
        let scale = size.scale
        let width = (Self.minimumHeaderWidth * scale.factor).rounded()
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            var strips: [TerminalTabsViewModel] = []
            for selected in [0, count / 2, count - 1] {
                let strip = await makeStrip(tabs: count, title: title)
                strip.select(id: strip.tabs[selected].id)
                strips.append(strip)
            }
            let content = VStack(spacing: Self.rowGap) {
                ForEach(Array(strips.enumerated()), id: \.offset) { _, strip in
                    TerminalTabBarView(viewModel: strip)
                }
            }
            .padding(.vertical, Self.rowGap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
            .appTheme(TextSizeSnapshotTests.theme(size))
            .environment(\.locale, Locale(identifier: language))
            let height = CGFloat(strips.count) * (scale.length(Layout.terminalHeaderHeight) + Self.rowGap) + Self.rowGap
            let window = SnapshotRenderer.window(
                with: content, appearance: appearance, size: NSSize(width: width, height: height)
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                window, name: "p-tabs-overflow-\(size.rawValue)-\(language)", appearance: appearanceName, in: directory
            )
            strips.forEach { $0.terminateAll() }
            window.close()
        }
    }
}
