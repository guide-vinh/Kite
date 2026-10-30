import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in step 10 evidence (`KITE_SNAPSHOT_DIR`, files `t-*.png`), light and dark: the terminal panel with the usual
/// Claude Code sample, and Vietnamese stacked diacritics on adjacent rows (clipping / overdraw check, glyph fallback
/// for `✻` and `⎿`). Terminals are REAL SwiftTerm views (never started). Fakes only.
@MainActor
struct TerminalPolishSnapshotTests {
    private static let tabTitles = ["claude — Kite", "zsh — Packages"]
    private static let panelSize = NSSize(width: Layout.windowDefaultWidth, height: 420)
    private static let esc = "\u{1B}["
    private static let vietnameseLine = "Tiếng Việt: Ẫ Ổ Ở Ệ Ự ằ ẫ ộ ữ ✻ ⎿"

    /// Adjacent rows in normal, bold, inverse (cell background shows overdraw) and dim, then a Claude-style block.
    static var vietnameseSample: String {
        let lines = [
            vietnameseLine,
            vietnameseLine,
            "\(esc)1m\(vietnameseLine)\(esc)0m",
            "\(esc)7m\(vietnameseLine)\(esc)0m",
            "\(esc)2m\(vietnameseLine)\(esc)0m",
            "\(esc)33m✻\(esc)0m Đang suy nghĩ… (ẤẦẨẪẬ ỐỒỔỖỘ ỚỜỞỠỢ)",
            "  ⎿  Đã đọc 3 tệp — Ừ, ỨNG DỤNG KIỂM THỬ",
            "% ",
        ]
        return lines.joined(separator: "\r\n")
    }

    private static func backdrop(_ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground).cgColor
        }
        return color
    }

    private func capturePanel(_ name: String, text: String, in directory: URL) async throws {
        let branch = BranchAccessory(state: .ready(GitStatusPresentation(
            status: GitStatusFactory.status(
                aheadBehind: GitAheadBehind(ahead: 2, behind: 1),
                root: SnapshotProject.root
            )
        )))
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let output = SampleTerminalOutput()
            let fixture = TerminalTestFixture()
            fixture.sessionProvider.queued = output.sessions(titles: Self.tabTitles)
            await fixture.loader.load()
            let terminal = fixture.makeViewModel()
            let panel = TerminalPanelView(viewModel: terminal, branch: branch)
            let window = SnapshotRenderer.window(with: panel, appearance: appearance, size: Self.panelSize)
            await SnapshotSessions.openTabs(Self.tabTitles.count, in: terminal)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(text)
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory, backdrop: Self.backdrop(appearance)
            )
            terminal.terminateAll()
            window.close()
        }
    }

    @Test func terminalPanel() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capturePanel("t-panel", text: ClaudeCodeSampleOutput.text, in: directory)
    }

    @Test func vietnameseGlyphs() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capturePanel("t-vi", text: Self.vietnameseSample, in: directory)
    }
}
