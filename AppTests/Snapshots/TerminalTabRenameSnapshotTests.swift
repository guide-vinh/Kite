import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, files `p-tabs-rename-<size>-<en|vi>-<light|dark>.png`), brief 43 A3/B2: the
/// terminal header in the key window (top row) and in a window that is not key (bottom row), Medium and Extra Large,
/// English and Vietnamese. Row 1: the second pill being renamed (the field, prefilled). Row 2: the same strip with the
/// second pill renamed, the first with a long folder title (tail truncation) and the third running another command
/// ("claude — Kite", kept whole). Rows 3 and 4: the renamed strip in a window that is not key, then with the strip
/// narrowed so every title truncates. Fakes only (no shell is started).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalTabRenameSnapshotTests {
    private static let rowGap: CGFloat = 12
    private static let width: CGFloat = 640
    private static let narrowWidth: CGFloat = 420
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    nonisolated static let languages = ["en", "vi"]

    private struct Texts {
        let titles: [String]
        let customName: String

        static func of(_ language: String) -> Texts {
            language == "vi"
                ? Texts(
                    titles: ["zsh — Tài liệu dự án dài", "zsh — Gói", "claude — Kite"], customName: "máy chủ phát triển"
                )
                : Texts(
                    titles: ["zsh — Packages and documents", "zsh — Sources", "claude — Kite"],
                    customName: "server"
                )
        }
    }

    private func makeStrip(_ texts: Texts) async -> TerminalTabsViewModel {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = texts.titles.map { FakeTerminalSession(title: $0) }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(texts.titles.count, in: terminal)
        return terminal
    }

    private func row(_ strip: TerminalTabsViewModel, state: ControlActiveState, width: CGFloat) -> some View {
        TerminalTabBarView(viewModel: strip)
            .frame(width: width, alignment: .leading)
            .environment(\.controlActiveState, state)
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalTabRenameSnapshotTests.self).pairs(
            TerminalTabRenameSnapshotTests.sizes,
            TerminalTabRenameSnapshotTests.languages
        )
    )
    func renamingAndRenamed(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let texts = Texts.of(language)
        let scale = size.scale
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let renaming = await makeStrip(texts)
            renaming.beginRename(id: renaming.tabs[1].id)
            let renamed = await makeStrip(texts)
            renamed.tabs[1].rename(to: texts.customName)
            renamed.select(id: renamed.tabs[1].id)
            let content = VStack(alignment: .leading, spacing: Self.rowGap) {
                row(renaming, state: .key, width: Self.width * scale.factor)
                row(renamed, state: .key, width: Self.width * scale.factor)
                row(renamed, state: .inactive, width: Self.width * scale.factor)
                row(renamed, state: .key, width: Self.narrowWidth * scale.factor)
            }
            .padding(.vertical, Self.rowGap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Palette(theme: AppSettings.appTheme.defaultValue).terminalBackground)
            .appTheme(TextSizeSnapshotTests.theme(size))
            .environment(\.locale, Locale(identifier: language))
            let rows: CGFloat = 4
            let height = rows * (scale.length(Layout.terminalHeaderHeight) + Self.rowGap) + Self.rowGap
            let window = SnapshotRenderer.window(
                with: content, appearance: appearance,
                size: NSSize(width: (Self.width * scale.factor).rounded(), height: height)
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                window, name: "p-tabs-rename-\(size.rawValue)-\(language)", appearance: appearanceName, in: directory
            )
            renaming.terminateAll()
            renamed.terminateAll()
            window.close()
        }
    }
}
