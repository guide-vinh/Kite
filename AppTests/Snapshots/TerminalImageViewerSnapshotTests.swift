import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
@testable import TerminalKit
import TerminalUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), G11 (FR-TERM-100): a real SwiftTerm view with Claude Code style output
/// that printed three renders, the pointer held with ⌘ over the second path (underlined once the file was found), in
/// Kite Sky Medium light and Extra Large dark (targeted: `TerminalImageViewerSnapshotTests/viewer()`).
/// - `g11-viewer-…`: the chosen placement, the viewer pane over the terminal's trailing half ("2 of 3").
/// - `g11-editor-…`: the alternative, the same image in the editor area above the terminal, for the ADR's comparison.
/// The shell is never started; nothing opens. An open `NSMenu` cannot be drawn offscreen, so the context menu is
/// asserted in `ImagePathClickTests`, not rendered.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalImageViewerSnapshotTests {
    private static let themes: [ThemeID] = [.kiteSky]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let windowSize = NSSize(width: 980, height: 440)
    private static let names = ["home-light.png", "home-dark.png", "settings.png"]
    private static let screen = "> render the home screen in both themes and settings\r\n\r\n"
        + "⏺ Rendered 3 screenshots for review:\r\n  ⎿  renders/home-light.png\r\n     renders/home-dark.png\r\n"
        + "     renders/settings.png\r\n\r\n⏺ All three are 1280 × 800. Want me to adjust spacing?\r\n"
    private static let hoveredRow = 4
    private static let hoveredColumn = 12
    private static let logger = Logger(subsystem: "kite.tests", category: "TerminalImageViewerSnapshotTests")

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func viewer() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let project = FileManager.default.temporaryDirectory
            .appending(path: "kite-g11-render-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: project.appending(path: "renders"),
            withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: project) } // test cleanup; failure is harmless
        let files = Self.names.map { project.appending(path: "renders/\($0)") }
        for file in files {
            try Data([1]).write(to: file)
        }
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    let scene = Scene(theme: theme, size: size, appearance: appearance, project: project, files: files)
                    try await render(scene, placement: .pane, name: name, in: directory)
                    try await render(scene, placement: .editor, name: name, in: directory)
                }
            }
        }
    }

    private struct Scene {
        let theme: ThemeID
        let size: UITextSize
        let appearance: NSAppearance.Name
        let project: URL
        let files: [URL]
    }

    private enum Placement: String {
        case pane = "viewer"
        case editor
    }

    private func render(_ scene: Scene, placement: Placement, name: String, in directory: URL) async throws {
        let session = try Self.session(scene)
        let view = session.terminalView
        let viewer = try await Self.viewer(files: scene.files)
        let content = Group {
            switch placement {
            case .pane:
                // The capture draws the SwiftTerm view over its whole frame, above the SwiftUI pane, so here the view
                // ends at the pane's edge (in the app it runs on under the pane, which covers it).
                TerminalImageViewerPane(viewer: viewer) {
                    HStack(spacing: 0) {
                        Self.terminal(view)
                            .frame(width: Self.windowSize.width - Self.paneWidth(scene.size))
                        Spacer(minLength: 0)
                    }
                }
            case .editor:
                VStack(spacing: 0) {
                    if let image = viewer.image {
                        ImagePreviewView(image: image)
                    }
                    Divider()
                    Self.terminal(view)
                        .frame(height: Self.windowSize.height / 2)
                }
            }
        }
        .environment(\.palette, Palette(theme: scene.theme))
        .environment(\.uiScale, scene.size.scale)
        .background(Color(nsColor: .textBackgroundColor))
        let window = SnapshotRenderer.window(with: content, appearance: scene.appearance, size: Self.windowSize)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        view.feed(text: Self.screen)
        try await hover(view, in: window)
        let file = "g11-\(placement.rawValue)-\(scene.theme.rawValue)-\(scene.size.rawValue)"
        try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory, terminalViews: [view])
    }

    private static func paneWidth(_ size: UITextSize) -> CGFloat {
        TerminalImageViewerPane<EmptyView>.width(
            in: windowSize.width, minimum: size.scale.length(Layout.terminalImageViewerMinWidth)
        )
    }

    private static func terminal(_ view: NSView) -> some View {
        TerminalHostView(hostedView: view, isSelected: true, mayTakeFocus: { false }, onFocusChange: { _ in })
            .padding(.vertical, Layout.terminalContentVerticalPadding)
            .padding(.horizontal, Layout.terminalContentHorizontalPadding)
    }

    private static func session(_ scene: Scene) throws -> SwiftTermSession {
        let theme = try KiteTheme.terminalTheme(
            for: scene.theme,
            appearance: #require(NSAppearance(named: scene.appearance))
        )
        let configuration = TerminalConfiguration(
            workingDirectory: scene.project,
            shellEnvironment: ShellEnvironment(
                shell: scene.project.appending(path: "zsh", directoryHint: .notDirectory), variables: [:],
                source: .loginShell
            ),
            fontName: "Menlo", fontSize: 13, theme: theme, projectRoot: scene.project
        )
        return SwiftTermSession(configuration: configuration, logger: logger, locale: Locale(identifier: "en_US"))
    }

    /// The viewer on the second of the three images, decoded by a fake loader (1280 × 800, a transparent part).
    private static func viewer(files: [URL]) async throws -> TerminalImageViewerViewModel {
        let images = FakeImageFileLoader()
        for file in files {
            try images.setImage(width: 1280, height: 800, fileSize: 412_000, for: file)
        }
        let viewer = TerminalImageViewerViewModel(
            images: images, fingerprint: { _ in nil }, quickLook: InertQuickLookPresenter(),
            reloadInterval: .seconds(3600), logger: logger
        )
        viewer.show(files, at: 1)
        await viewer.loadTask?.value
        return viewer
    }

    /// ⌘ held over the second path, until the check found the file and underlined it.
    private func hover(_ view: KiteTerminalView, in window: NSWindow) async throws {
        let size = try #require(view.cellSize)
        let point = CGPoint(
            x: (CGFloat(Self.hoveredColumn) + 0.5) * size.width,
            y: view.frame.height - (CGFloat(Self.hoveredRow) + 0.5) * size.height
        )
        let event = try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: view.convert(point, to: nil), modifierFlags: .command,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 0, pressure: 0
        ))
        view.pathHover.mouseMoved(with: event)
        await view.pathHover.imageVerifier.checkTask?.value
        #expect(view.pathHover.hoveredImage?.path == "renders/home-dark.png", "the hovered path is underlined")
    }
}
