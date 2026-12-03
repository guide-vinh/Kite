import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
@testable import TerminalKit
import TerminalUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief KX-05: a real Kite-engine terminal view, hosted as the panel
/// hosts it, with agent-style output, scrolled 30 lines up while more output arrives: the "New output" pill at the
/// bottom centre, at rest and hovered, in English and Vietnamese, in the Kite Sky terminal theme. Light and dark:
/// `kx05-newoutput-<en|vi>-<rest|hover>-kite-<light|dark>.png`. The shell is never started. As in
/// `TerminalTransferSnapshotTests`, the image is the grid's own `draw(_:)` with the pill drawn over it at its frame
/// (a window capture cannot read the grid's layer surfaces); the window itself is captured and audited (the pill is
/// an ordinary view, so its label's contrast is judged from the captured pixels). The SwiftTerm engine has no pill.
@MainActor
struct TerminalNewOutputSnapshotTests {
    private static let windowSize = NSSize(width: 640, height: 300)
    private static let languages = ["en", "vi"]
    private static let scrolledLines = 30
    private static let logger = Logger(subsystem: "kite.tests", category: "TerminalNewOutputSnapshotTests")

    private struct Sample: View {
        let view: NSView

        var body: some View {
            TerminalHostView(hostedView: view, isSelected: true, mayTakeFocus: { false }, onFocusChange: { _ in })
                .padding(.vertical, Layout.terminalContentVerticalPadding)
                .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                .background(Color(nsColor: .textBackgroundColor))
        }
    }

    /// Agent-style output: tool lines and their results, numbered so the scrolled-up view is easy to read.
    private static var history: String {
        (0 ..< 80).map { index in
            index.isMultiple(of: 4) ? "⏺ Read(src/Module\(index).swift)\r\n" : "  ⎿  step \(index): 12 lines\r\n"
        }.joined()
    }

    private static func configuration(in directory: URL, appearance: NSAppearance.Name) throws
        -> TerminalConfiguration
    {
        let theme = try KiteTheme.terminalTheme(for: .kiteSky, appearance: #require(NSAppearance(named: appearance)))
        return TerminalConfiguration(
            workingDirectory: directory,
            shellEnvironment: ShellEnvironment(
                shell: directory.appending(path: "zsh", directoryHint: .notDirectory), variables: [:],
                source: .loginShell
            ),
            fontName: "Menlo", fontSize: 13, theme: theme
        )
    }

    @Test(.tags(.rendering), .runsRendering, .enabled(if: SnapshotRenderer.isEnabled))
    func newOutputPillOnTheKiteEngine() async throws {
        let output = try #require(try SnapshotRenderer.outputDirectory())
        let directory = FileManager.default.temporaryDirectory.appending(path: "kite-kx05-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let matrix = RenderMatrix(suite: Self.self)
        for language in matrix.languages(Self.languages) {
            for appearance in matrix.with(language: language, in: Self.languages).appearances() {
                for hovered in [false, true] {
                    try await render(
                        language: language, hovered: hovered, appearance: appearance, directory: directory,
                        output: output
                    )
                }
            }
        }
    }

    /// Not opt-in: the pill's label on each of its fills (rest, hover, press) meets WCAG AA in light and dark.
    @Test func theLabelMeetsAAOnEveryFill() throws {
        for (name, appearance) in AppearanceColorResolver.appearances {
            let label = try AppearanceColorResolver.resolve(.labelColor, in: appearance)
            let base = try AppearanceColorResolver.resolve(.windowBackgroundColor, in: appearance)
            var fills = [("rest", [base])]
            for (state, fill) in [("hover", NSColor.quaternarySystemFill), ("press", NSColor.tertiarySystemFill)] {
                try fills.append((state, [base, AppearanceColorResolver.resolve(fill, in: appearance)]))
            }
            for (state, layers) in fills {
                let ratio = WCAGContrast.ratio(foreground: label, layers: layers)
                #expect(ratio >= WCAGContrast.text, "\(name) \(state): \(WCAGContrast.format(ratio))")
            }
        }
    }

    private func render(
        language: String, hovered: Bool, appearance: (name: String, appearance: NSAppearance.Name), directory: URL,
        output: URL
    ) async throws {
        let session = try KiteTerminalSession(
            configuration: Self.configuration(in: directory, appearance: appearance.appearance), options: .default,
            logger: Self.logger, locale: Locale(identifier: "en_US")
        )
        let view = session.gridView
        try view.newOutputPill.setTitle(
            Self.string("terminal.newOutput.title", language: language),
            help: Self.string("terminal.newOutput.help", language: language)
        )
        let window = SnapshotRenderer.window(
            with: Sample(view: view), appearance: appearance.appearance, size: Self.windowSize
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        session.engine.feed(Array(Self.history.utf8))
        view.renderNextFrame()
        view.scrollViewport(by: Self.scrolledLines)
        _ = view.drawnRows // The display frame: the scroll is flushed (KX-07).
        session.engine.feed(Array("⏺ Bash(make test)\r\n  ⎿  Running…\r\n".utf8))
        view.renderNextFrame()
        #expect(view.isNewOutputPillShown)
        if hovered {
            let pill = view.newOutputPill
            let centre = pill.convert(CGPoint(x: pill.bounds.midX, y: pill.bounds.midY), to: nil)
            try pill.mouseEntered(with: #require(NSEvent.mouseEvent(
                with: .mouseMoved, location: centre, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0
            )))
        }
        window.displayIfNeeded()
        let name = "kx05-newoutput-\(language)-\(hovered ? "hover" : "rest")-kite-\(appearance.name)"
        // Audits the window (the pill's label, its contrast from the captured pixels); the PNG is the direct drawing.
        _ = try #require(await SnapshotRenderer.capture(window, snapshot: name))
        let image = try TerminalTransferSnapshotTests.drawDirectly(view, overlays: [view.newOutputPill])
        try SnapshotRenderer.write(image, to: output.appending(path: "\(name).png"))
    }

    /// `key` in `language`, from TerminalKit's own catalog.
    private static func string(_ key: String, language: String) throws -> String {
        let path = try #require(TerminalNewOutputStrings.bundle.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}
