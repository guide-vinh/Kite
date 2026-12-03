import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
@testable import TerminalKit
import TerminalUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 49 Peer 4 (FR-TERM-24): a real terminal view of each engine,
/// hosted as the panel hosts it (`TerminalHostView` inset by the content padding), fed three commands as Kite's zsh
/// script reports them — `make test` (exit 1), `ls` (exit 0), `sleep 9` stopped with ⌃C (exit 130) — and an idle
/// prompt: the failure bars sit in the left padding of the two failed prompts only. Light and dark:
/// `p4-failure-<kite|swiftterm>-<light|dark>.png`. The shell is never started.
///
/// Step 49 fix round 1 item 3: every capture (the PNGs, and `failureBarsAreDrawnWholeOnBothEngines`, which always
/// runs) also checks that each bar is drawn whole: no ancestor clips its rect (`TerminalFailureMarkGeometry`) and every
/// pixel row of the bar is red in the captured window.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalFailureMarkSnapshotTests {
    private static let windowSize = NSSize(width: 640, height: 300)

    private struct Sample: View {
        let view: NSView

        var body: some View {
            TerminalHostView(hostedView: view, isSelected: true, mayTakeFocus: { false }, onFocusChange: { _ in })
                .padding(.vertical, Layout.terminalContentVerticalPadding)
                .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                .background(Color(nsColor: .textBackgroundColor))
        }
    }

    private static func stream(nonce: String) -> [UInt8] {
        let osc = { (body: String) in "\u{1B}]" + body + "\u{07}" }
        let prompt = osc("133;A") + osc("633;A")
        func command(_ text: String, _ output: [String], exit: Int) -> String {
            "% \(text)\r\n" + osc("633;E;\(text);\(nonce)") + osc("133;C") + osc("633;C;\(nonce)")
                + output.map { $0 + "\r\n" }.joined() + osc("133;D;\(exit)") + osc("633;D;\(exit);\(nonce)")
        }
        let text = prompt + command("make test", ["Building…", "error: 2 tests failed"], exit: 1)
            + prompt + command("ls", ["notes.md  src  tests"], exit: 0)
            + prompt + command("sleep 9", ["^C"], exit: 130) + prompt + "% "
        return Array(text.utf8)
    }

    private static func configuration(in directory: URL) -> TerminalConfiguration {
        TerminalConfiguration(
            workingDirectory: directory,
            shellEnvironment: ShellEnvironment(
                shell: directory.appending(path: "zsh", directoryHint: .notDirectory), variables: [:],
                source: .loginShell
            ),
            fontName: "Menlo", fontSize: 13,
            shellIntegration: ShellIntegrationSetup(wrapperFolder: directory.appending(path: "wrapper"))
        )
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func failureMarksOnBothEngines() async throws {
        let output = try #require(try SnapshotRenderer.outputDirectory())
        try await renderBothEngines(into: output)
    }

    /// Not opt-in: the same windows, captured without writing files, with the geometry and pixel checks.
    @Test func failureBarsAreDrawnWholeOnBothEngines() async throws {
        try await renderBothEngines(into: nil)
    }

    /// Both engines in light and dark; writes the PNGs into `output` when given.
    private func renderBothEngines(into output: URL?) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "kite-p4-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let logger = Logger(subsystem: "kite.tests", category: "TerminalFailureMarkSnapshotTests")
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let kite = KiteTerminalSession(
                configuration: Self.configuration(in: directory), options: .default, logger: logger,
                locale: Locale(identifier: "en_US")
            )
            try await render(
                kite.gridView,
                name: "p4-failure-kite",
                appearance: (appearanceName, appearance),
                in: output
            ) {
                kite.engine.feed(Self.stream(nonce: kite.environment["KITE_SHELL_INTEGRATION_NONCE"] ?? ""))
                kite.applyHostChanges()
                kite.gridView.renderNextFrame()
            }
            #expect(kite.gridView.failureMarkView.marks.map(\.exitStatus) == [1, 130])
            let swiftTerm = SwiftTermSession(
                configuration: Self.configuration(in: directory), logger: logger, locale: Locale(identifier: "en_US")
            )
            let view = try #require(swiftTerm.kiteView)
            let nonce = swiftTerm.environment.first { $0.hasPrefix("KITE_SHELL_INTEGRATION_NONCE=") }?
                .split(separator: "=", maxSplits: 1).last.map(String.init) ?? ""
            try await render(
                view,
                name: "p4-failure-swiftterm",
                appearance: (appearanceName, appearance),
                in: output,
                terminalViews: [view]
            ) {
                view.feed(byteArray: Self.stream(nonce: nonce)[...])
                swiftTerm.handlePendingShellMarks()
                view.updateFailureMarks()
            }
            #expect(view.failureMarkView.marks.map(\.exitStatus) == [1, 130])
        }
    }

    private func render(
        _ view: NSView, name: String, appearance: (name: String, value: NSAppearance.Name), in output: URL?,
        terminalViews: [NSView] = [], feed: () -> Void
    ) async throws {
        let window = SnapshotRenderer.window(
            with: Sample(view: view), appearance: appearance.value, size: Self.windowSize
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        feed()
        // Audited only for the opt-in renders (`output`), so the always-run check does not audit the same windows
        // again.
        var image = try #require(await SnapshotRenderer.capture(
            window, snapshot: output.map { _ in "\(name)-\(appearance.name)" }, terminalViews: terminalViews
        ))
        // In the view (SwiftTerm) or beside it, in its superview (the Kite engine's grid).
        let candidates = view.subviews + (view.superview?.subviews ?? [])
        let markView = try #require(candidates.compactMap { $0 as? TerminalFailureMarkView }.first)
        let frameView = try #require(window.contentView?.superview ?? window.contentView)
        if let grid = view as? TerminalGridView {
            // The grid's text is not in a window capture (`TerminalGridCapture`): drawn over its place.
            image = try TerminalGridCapture.overlay([grid], on: image, frameView: frameView)
            Self.expectText(of: grid, in: image, frameView: frameView, label: "\(name)-\(appearance.name)")
        }
        TerminalFailureMarkGeometry.expectBarsDrawnWhole(
            of: markView, in: image, frameView: frameView, label: "\(name)-\(appearance.name)"
        )
        let scale = CGFloat(image.pixelsWide) / frameView.bounds.width
        let composite = try #require(TerminalFailureMarkGeometry.layerComposite(of: frameView, scale: scale))
        TerminalFailureMarkGeometry.expectBarsDrawnWhole(
            of: markView, in: composite, frameView: frameView, label: "\(name)-\(appearance.name) layers"
        )
        if let output {
            try SnapshotRenderer.write(image, to: output.appending(path: "\(name)-\(appearance.name).png"))
        }
    }

    /// The fed commands' text shows in the grid's place: enough pixels differ from its empty bottom-right corner.
    private static func expectText(of grid: NSView, in image: NSBitmapImageRep, frameView: NSView, label: String) {
        let place = CapturePixels.place(of: grid, in: frameView)
        let corner = CGPoint(x: place.maxX - cornerInset, y: place.maxY - cornerInset)
        guard let background = CapturePixels.color(in: image, at: corner, frameView: frameView) else {
            Issue.record("\(label): no pixel at the grid's corner")
            return
        }
        let ink = CapturePixels.inkPixels(
            in: image, rect: place, frameView: frameView, background: background, step: inkStep
        )
        #expect(ink > minimumInk, "\(label): the grid's text is missing from the capture (\(ink) pixels)")
    }

    /// Where the empty background is sampled (points in from the grid's bottom-right corner), how densely the grid is
    /// read (every `inkStep`-th pixel), and how many pixels of text at least: the four commands draw thousands.
    private static let cornerInset: CGFloat = 4
    private static let inkStep = 2
    private static let minimumInk = 200
}
