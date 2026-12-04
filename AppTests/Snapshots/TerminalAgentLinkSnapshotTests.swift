import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
@testable import TerminalKit
import TerminalUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), step 50 X4b (FR-TERM-55): a real Kite terminal view, hosted
/// as the panel hosts it, with Claude Code style tool lines on screen and the pointer held with ⌘ over the path in
/// `Update(src/Parser.swift)`, after the check found the file in the (temp) project: Kite's underline under the path
/// only. Light and dark: `s50-agentlink-kite-<light|dark>.png`. The shell is never started; nothing opens.
/// The image is the grid's own `draw(_:)` (as in `TerminalTransferSnapshotTests`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalAgentLinkSnapshotTests {
    private static let windowSize = NSSize(width: 640, height: 300)
    private static let screen = "> fix the parser\r\n\r\n⏺ Update(src/Parser.swift)\r\n"
        + "  ⎿  Updated src/Parser.swift with 2 additions\r\n\r\n⏺ Read(docs/notes.md)\r\n  ⎿  Read 12 lines\r\n"
    /// The hovered cell: inside `src/Parser.swift` on the `Update(` row.
    private static let hoveredRow = 2
    private static let hoveredColumn = 14
    private static let logger = Logger(subsystem: "kite.tests", category: "TerminalAgentLinkSnapshotTests")

    private struct Sample: View {
        let view: NSView

        var body: some View {
            TerminalHostView(hostedView: view, isSelected: true, mayTakeFocus: { false }, onFocusChange: { _ in })
                .padding(.vertical, Layout.terminalContentVerticalPadding)
                .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                .background(Color(nsColor: .textBackgroundColor))
        }
    }

    private static func configuration(project: URL, appearance: NSAppearance.Name) throws -> TerminalConfiguration {
        let theme = try KiteTheme.terminalTheme(for: .kiteSky, appearance: #require(NSAppearance(named: appearance)))
        return TerminalConfiguration(
            workingDirectory: project,
            shellEnvironment: ShellEnvironment(
                shell: project.appending(path: "zsh", directoryHint: .notDirectory), variables: [:],
                source: .loginShell
            ),
            fontName: "Menlo", fontSize: 13, theme: theme, projectRoot: project
        )
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func hoveredAgentPathOnBothEngines() async throws {
        let output = try #require(try SnapshotRenderer.outputDirectory())
        let project = FileManager.default.temporaryDirectory.appending(path: "kite-s50x4b-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: project.appending(path: "docs"), withIntermediateDirectories: true)
        try Data("struct Parser {}\n".utf8).write(to: project.appending(path: "src/Parser.swift"))
        try Data("notes\n".utf8).write(to: project.appending(path: "docs/notes.md"))
        defer { try? FileManager.default.removeItem(at: project) } // test cleanup; failure is harmless
        for appearance in RenderMatrix(suite: Self.self).appearances() {
            let configuration = try Self.configuration(project: project, appearance: appearance.appearance)
            try await renderKite(configuration, appearance: appearance, output: output)
        }
    }

    private func renderKite(
        _ configuration: TerminalConfiguration, appearance: (name: String, appearance: NSAppearance.Name), output: URL
    ) async throws {
        let session = KiteTerminalSession(
            configuration: configuration, options: .default, logger: Self.logger, locale: Locale(identifier: "en_US")
        )
        let view = session.gridView
        let window = SnapshotRenderer.window(
            with: Sample(view: view), appearance: appearance.appearance, size: Self.windowSize
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        session.engine.feed(Array(Self.screen.utf8))
        view.renderNextFrame()
        let cell = view.renderer.cellRect(row: Self.hoveredRow, column: Self.hoveredColumn, span: 1)
        try view.mouseMoved(with: Self.event(
            at: view.convert(CGPoint(x: cell.midX, y: cell.midY), to: nil),
            in: window
        ))
        await view.pathLinkVerifier.checkTask?.value
        #expect(view.linkHover.target?.uri == "src/Parser.swift", "the hovered path is underlined")
        view.renderNextFrame()
        window.displayIfNeeded()
        let image = try TerminalTransferSnapshotTests.drawDirectly(view, overlays: [])
        let name = "s50-agentlink-kite-\(appearance.name)"
        // The image is the grid view's own drawing, not the window's: the window is audited without contrast.
        SnapshotAudit.run(window, bitmap: nil, snapshot: name)
        try SnapshotRenderer.write(image, to: output.appending(path: "\(name).png"))
    }

    /// A pointer move with ⌘ held at `location` (window coordinates).
    private static func event(at location: CGPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: location, modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 0, pressure: 0
        ))
    }
}
