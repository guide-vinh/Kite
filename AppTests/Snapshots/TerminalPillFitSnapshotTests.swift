import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Step 50 W5 evidence (`KITE_SNAPSHOT_DIR`, `fit-strip-<size>-<en|vi>-<light|dark>.png`): pills fitted to their
/// titles at Small and Extra Large, English and Vietnamese titles. Rows: short titles at a wide header (no dead room
/// after "Kite" or "Tests"); short and long titles with a bell mark and an ended shell; the minimum window's header
/// overflowing with the first pill selected (whole pills, the room after them empty, no agent chevron) and with the
/// last one selected. Fake sessions only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalPillFitSnapshotTests {
    private static let rowGap: CGFloat = 12
    nonisolated static let sizes: [UITextSize] = [.small, .extraLarge]
    nonisolated static let languages = ["en", "vi"]
    /// A wide header and the minimum window's (at Medium; scaled with the text size).
    private static let wideHeader: CGFloat = 900
    private static let minimumHeader = TerminalTabStripOverflowTests.narrowHeader
    private static let titles = [
        "en": (
            short: ["Kite", "Tests", "Docs", "zsh"],
            mixed: ["Kite", "release notes for the next version", "a", "make test"]
        ),
        "vi": (
            short: ["Kite", "Kiểm thử", "Tài liệu", "zsh"],
            mixed: ["Kite", "ghi chú phát hành cho phiên bản sau", "a", "chạy thử"]
        ),
    ]

    private func strip(_ titles: [String]) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = titles.map { FakeTerminalSession(title: "zsh — \($0)") }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(titles.count, in: terminal)
        return terminal
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalPillFitSnapshotTests.self).pairs(
            TerminalPillFitSnapshotTests.sizes,
            TerminalPillFitSnapshotTests.languages
        )
    )
    func fittedStrips(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let titles = try #require(Self.titles[language])
        let scale = size.scale
        let wide = (Self.wideHeader * scale.factor).rounded()
        let narrow = (Self.minimumHeader * scale.factor).rounded()
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let short = await strip(titles.short)
            let mixed = await strip(titles.mixed)
            mixed.select(id: mixed.tabs[0].id)
            (mixed.tabs[2].session as? FakeTerminalSession)?.simulateBell()
            (mixed.tabs[3].session as? FakeTerminalSession)?.simulateExit(.exited(0))
            let first = await strip(titles.mixed + titles.short)
            first.select(id: first.tabs[0].id)
            let last = await strip(titles.mixed + titles.short)
            if let tab = last.tabs.last {
                last.select(id: tab.id)
            }
            let rows: [(TerminalTabsViewModel, CGFloat)] = [
                (short, wide),
                (mixed, wide),
                (first, narrow),
                (last, narrow),
            ]
            let content = VStack(alignment: .leading, spacing: Self.rowGap) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    TerminalTabBarView(viewModel: row.0)
                        .frame(width: row.1)
                }
            }
            .padding(.vertical, Self.rowGap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
            .appTheme(TextSizeSnapshotTests.theme(size))
            .environment(\.locale, Locale(identifier: language))
            let height = CGFloat(rows.count) * (scale.length(Layout.terminalHeaderHeight) + Self.rowGap) + Self.rowGap
            let window = SnapshotRenderer.window(
                with: content, appearance: appearance, size: NSSize(width: wide, height: height)
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                window, name: "fit-strip-\(size.rawValue)-\(language)", appearance: appearanceName, in: directory
            )
            rows.forEach { $0.0.terminateAll() }
            window.close()
        }
    }
}
