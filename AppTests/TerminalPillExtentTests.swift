import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// UX2-02: inactive terminal pills show their extent (a faint outline at rest) and short titles are not padded to
/// the overflow minimum, so the strip reads as tabs, not scattered words.
@MainActor
@Suite(.serialized)
struct TerminalPillExtentTests {
    private static let size = NSSize(width: 900, height: Layout.terminalHeaderHeight.base)

    @Test func onlyAPillAtRestDrawsTheFaintOutline() {
        #expect(TerminalPillRestEdge.edge(for: .rest) == .panelStroke)
        for state in [ChipState.hover, .pressed, .selected] {
            #expect(TerminalPillRestEdge.edge(for: state) == nil, "\(state)")
        }
    }

    /// Three short titles inline: each pill hugs its title (narrower than the overflow minimum), never below the inline
    /// floor, and the pills sit `terminalPillSpacing` apart.
    @Test func shortTitlesAreNotPaddedToTheOverflowMinimum() async throws {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = ["zsh — a", "zsh — b", "zsh — c"].map { FakeTerminalSession(title: $0) }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(3, in: terminal)
        let content = TerminalTabBarView(viewModel: terminal)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        let window = SnapshotRenderer.window(with: content, appearance: .darkAqua, size: Self.size)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        let root = try #require(window.contentView)
        let pills = probes(in: root).map { $0.convert($0.bounds, to: nil) }.sorted { $0.minX < $1.minX }
        #expect(pills.count == 3)
        for pill in pills {
            #expect(pill.width < Layout.terminalTabMinWidth.base, "padded: \(pill.width)")
            #expect(pill.width >= Layout.terminalTabInlineMinWidth.base - 0.5, "below the floor: \(pill.width)")
        }
        for (left, right) in zip(pills, pills.dropFirst()) {
            #expect(abs(right.minX - left.maxX - Layout.terminalPillSpacing.base) < 1, "gap \(right.minX - left.maxX)")
        }
    }

    private func probes(in view: NSView) -> [NSView] {
        (view is HoverRecheckView ? [view] : []) + view.subviews.flatMap(probes(in:))
    }
}
