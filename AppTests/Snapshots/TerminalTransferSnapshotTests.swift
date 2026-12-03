import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
@testable import TerminalKit
import TerminalUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), step 50 W2 and A8: a real terminal view of each engine, hosted as the
/// panel hosts it, with a prompt and a command on screen, (1) while a file drag hovers (the drop highlight) and (2)
/// after ⌘V of an image outside Claude Code and Codex (the hint at the bottom), in English and Vietnamese, in the Kite
/// Sky terminal theme. The drop highlight sits in the padding around the terminal (step 50 X4b), so the Kite engine's
/// image keeps a margin of the panel around the grid. Light and dark: `s50-drop-<kite|swiftterm>-<light|dark>.png`,
/// `s50-imagehint-<en|vi>-<kite|swiftterm>-<light|dark>.png`. The shell is never started. The Kite engine draws its
/// text into layer surfaces a window capture cannot read, so its image is the terminal alone: its own `draw(_:)` with
/// the highlight or hint drawn over it at their frames (as `TerminalCursorSnapshotTests` does for the grid).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalTransferSnapshotTests {
    private static let windowSize = NSSize(width: 640, height: 300)
    private static let screen = "% ls\r\nnotes.md  screenshots  src\r\n% claude --version\r\n2.1.3\r\n% "
    private static let logger = Logger(subsystem: "kite.tests", category: "TerminalTransferSnapshotTests")

    private struct Sample: View {
        let view: NSView

        var body: some View {
            TerminalHostView(hostedView: view, isSelected: true, mayTakeFocus: { false }, onFocusChange: { _ in })
                .padding(.vertical, Layout.terminalContentVerticalPadding)
                .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                .background(Color(nsColor: .textBackgroundColor))
        }
    }

    private enum State {
        case dropHover
        case imageHint(language: String)

        var name: String {
            switch self {
            case .dropHover: "s50-drop"
            case let .imageHint(language): "s50-imagehint-\(language)"
            }
        }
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

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func dropHighlightAndImageHintOnBothEngines() async throws {
        let output = try #require(try SnapshotRenderer.outputDirectory())
        let directory = FileManager.default.temporaryDirectory.appending(path: "kite-s50-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let languages = ["en", "vi"]
        let matrix = RenderMatrix(suite: Self.self)
        let states = [State.dropHover] + matrix.languages(languages).map { State.imageHint(language: $0) }
        for state in states {
            // The hint's locale is a variant axis; the drop highlight has no text.
            let byState = if case let .imageHint(language) = state {
                matrix.with(language: language, in: languages)
            } else {
                matrix
            }
            for appearance in byState.appearances() {
                try await renderKite(state, appearance: appearance, directory: directory, output: output)
                try await renderSwiftTerm(state, appearance: appearance, directory: directory, output: output)
            }
        }
    }

    private func renderKite(
        _ state: State, appearance: (name: String, appearance: NSAppearance.Name), directory: URL, output: URL
    ) async throws {
        let session = try KiteTerminalSession(
            configuration: Self.configuration(in: directory, appearance: appearance.appearance), options: .default,
            logger: Self.logger, locale: Locale(identifier: "en_US")
        )
        let view = session.gridView
        let window = SnapshotRenderer.window(
            with: Sample(view: view), appearance: appearance.appearance, size: Self.windowSize
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        session.engine.feed(Array(Self.screen.utf8))
        view.renderNextFrame()
        try show(state, on: view.transfer)
        window.displayIfNeeded()
        let image = try Self.drawDirectly(view, overlays: [view.transfer.highlightView, view.transfer.hintView])
        let name = "\(state.name)-kite-\(appearance.name)"
        // The image is the grid's and the overlays' own drawing, not the window's: audited without contrast.
        SnapshotAudit.run(window, bitmap: nil, snapshot: name)
        try SnapshotRenderer.write(image, to: output.appending(path: "\(name).png"))
    }

    private func renderSwiftTerm(
        _ state: State, appearance: (name: String, appearance: NSAppearance.Name), directory: URL, output: URL
    ) async throws {
        let session = try SwiftTermSession(
            configuration: Self.configuration(in: directory, appearance: appearance.appearance), logger: Self.logger,
            locale: Locale(identifier: "en_US")
        )
        let view = session.terminalView
        try await render(
            view,
            transfer: view.transfer,
            state: state,
            name: "\(state.name)-swiftterm",
            appearance: appearance,
            output: output,
            terminalViews: [view]
        ) {
            view.feed(text: Self.screen)
        }
    }

    private func render(
        _ view: NSView, transfer: TerminalTransferController, state: State, name: String,
        appearance: (name: String, appearance: NSAppearance.Name), output: URL, terminalViews: [NSView] = [],
        feed: () -> Void
    ) async throws {
        let window = SnapshotRenderer.window(
            with: Sample(view: view),
            appearance: appearance.appearance,
            size: Self.windowSize
        )
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        feed()
        try show(state, on: transfer)
        let snapshot = "\(name)-\(appearance.name)"
        let image = try #require(await SnapshotRenderer.capture(
            window, snapshot: snapshot, terminalViews: terminalViews
        ))
        try SnapshotRenderer.write(image, to: output.appending(path: "\(snapshot).png"))
    }

    private func show(_ state: State, on transfer: TerminalTransferController) throws {
        switch state {
        case .dropHover:
            transfer.setHighlighted(true)
        case let .imageHint(language):
            transfer.hintDuration = .seconds(60)
            try transfer.showHint(Self.hint(language: language))
        }
    }

    /// The grid's own `draw(_:)` into a flipped bitmap at 2×, with `margin` of the panel's background around it (the
    /// drop highlight lies in that padding, step 50 X4b), then each visible overlay's own drawing at its frame.
    static func drawDirectly(
        _ view: TerminalGridView, overlays: [NSView], margin: CGFloat = 8
    ) throws -> NSBitmapImageRep {
        let scale: CGFloat = 2
        let canvas = view.bounds.insetBy(dx: -margin, dy: -margin)
        let width = Int(canvas.width * scale), height = Int(canvas.height * scale)
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.textBackgroundColor.setFill()
            CGRect(origin: .zero, size: canvas.size).fill()
            context.translateBy(x: margin, y: margin)
            view.draw(view.bounds)
            for overlay in overlays where !overlay.isHidden {
                guard let bitmap = overlay.bitmapImageRepForCachingDisplay(in: overlay.bounds) else {
                    continue
                }
                overlay.cacheDisplay(in: overlay.bounds, to: bitmap)
                bitmap.draw(
                    in: overlay.convert(overlay.bounds, to: view),
                    from: .zero,
                    operation: .sourceOver,
                    fraction: 1,
                    respectFlipped: true,
                    hints: nil
                )
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return try NSBitmapImageRep(cgImage: #require(context.makeImage()))
    }

    /// The hint in `language`, from TerminalKit's own catalog.
    private static func hint(language: String) throws -> String {
        let path = try #require(TerminalTransferStrings.bundle.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: "terminal.paste.imageHint", value: nil, table: nil)
    }
}
