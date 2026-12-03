import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
@testable import TerminalKit
import TerminalUI
import Testing

/// G7 (FR-TERM-104): the agent-turn row cue on a real Kite-engine terminal view, hosted as the panel hosts it, in the
/// Kite Sky terminal theme, after Previous Agent Turn landed on the second of two Claude-style turns. Opt-in PNGs
/// (`KITE_SNAPSHOT_DIR`): `g7-turn-cue-<size>-kite-<light|dark>.png`, light Medium and dark Extra Large in the reduced
/// matrix; the terminal font follows the size's text scale (`UIScale.textSize`), as a larger text setting would pick
/// a larger terminal font. Always (no PNG): the cue covers exactly the turn's row, across the view.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalAgentTurnCueSnapshotTests {
    private static let windowSize = NSSize(width: 640, height: 300)
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let fontSize: CGFloat = 13
    private static let logger = Logger(subsystem: "kite.tests", category: "TerminalAgentTurnCueSnapshotTests")

    private struct Sample: View {
        let view: NSView

        var body: some View {
            TerminalHostView(hostedView: view, isSelected: true, mayTakeFocus: { false }, onFocusChange: { _ in })
                .padding(.vertical, Layout.terminalContentVerticalPadding)
                .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                .background(Color(nsColor: .textBackgroundColor))
        }
    }

    /// Two turns of a Claude-style transcript, placed as the session places them, with answers under each.
    private static func feedTurns(_ engine: TerminalEngine) {
        engine.feed(Array("\u{1B}[2m╭ Sample Agent ─ ~/work/lantern\u{1B}[0m\r\n".utf8))
        for (prompt, answers) in [("explain the parser", 14), ("fix the failing tests", 6)] {
            engine.armAgentTurn()
            engine.feed(Array("\u{1B}[2m> \u{1B}[0m\(prompt)\r\n".utf8))
            engine.confirmAgentTurn()
            engine.closeAgentTurn()
            let lines = (1 ... answers).map { index in
                index.isMultiple(of: 3)
                    ? "  ⎿  Read \(index * 10) lines\r\n" : "⏺ Step \(index): checked File\(index).swift\r\n"
            }
            engine.feed(Array(lines.joined().utf8))
        }
        engine.feed(Array("\u{1B}[38;5;244m╭────────────────────────────╮\r\n│ > \u{1B}[0m".utf8))
    }

    private static func configuration(in directory: URL, size: UITextSize, appearance: NSAppearance.Name) throws
        -> TerminalConfiguration
    {
        let theme = try KiteTheme.terminalTheme(for: .kiteSky, appearance: #require(NSAppearance(named: appearance)))
        return TerminalConfiguration(
            workingDirectory: directory,
            shellEnvironment: ShellEnvironment(
                shell: directory.appending(path: "zsh", directoryHint: .notDirectory), variables: [:],
                source: .loginShell
            ),
            fontName: "Menlo", fontSize: Double(size.scale.textSize(Self.fontSize)), theme: theme
        )
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func theCueOnTheTurnRow() async throws {
        let output = try #require(try SnapshotRenderer.outputDirectory())
        try await renderAll(into: output)
    }

    /// Not opt-in: the same windows, without files.
    @Test func theCueCoversExactlyTheTurnRow() async throws {
        try await renderAll(into: nil)
    }

    private func renderAll(into output: URL?) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "kite-g7-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for appearance in matrix.with(size: size, in: Self.sizes).appearances() {
                try await render(size: size, appearance: appearance, directory: directory, output: output)
            }
        }
    }

    private func render(
        size: UITextSize, appearance: (name: String, appearance: NSAppearance.Name), directory: URL, output: URL?
    ) async throws {
        let session = try KiteTerminalSession(
            configuration: Self.configuration(in: directory, size: size, appearance: appearance.appearance),
            options: .default, logger: Self.logger, locale: Locale(identifier: "en_US")
        )
        let view = session.gridView
        view.turnCueView.reduceMotion = { true }
        let window = SnapshotRenderer.window(
            with: Sample(view: view), appearance: appearance.appearance, size: Self.windowSize
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        Self.feedTurns(session.engine)
        view.renderNextFrame()
        let lines = session.engine.agentTurnLines
        try #require(lines.count == 2)
        #expect(session.jumpToAgentTurn(.previous))
        _ = view.drawnRows // The display frame: the scroll is flushed (KX-07).
        let row = try #require(view.turnCueRect(forLine: lines[1]))
        #expect(view.shownTurnCueLine == lines[1])
        #expect(view.turnCueFrame == row, "the cue sits on the turn's row")
        #expect(row.minX == 0 && row.width == view.bounds.width, "across the whole view")
        #expect(view.bounds.contains(row), "inside the view: it never covers the tab strip or the padding")
        window.displayIfNeeded()
        let name = "g7-turn-cue-\(size.rawValue)-kite-\(appearance.name)"
        // Drawn first, while the cue is still shown (it hides after `agentTurnCueHold`); the window is audited after.
        if let output {
            let image = try TerminalTransferSnapshotTests.drawDirectly(view, overlays: [view.turnCueView])
            try SnapshotRenderer.write(image, to: output.appending(path: "\(name).png"))
        }
        _ = try #require(await SnapshotRenderer.capture(window, snapshot: output.map { _ in name }))
    }
}
