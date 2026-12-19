import AppKit
import CoreKit
@testable import Kite
import SwiftUI
@testable import TerminalKit
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for brief 50 W3, the cursor:
/// - `cursor-kite-<shape>-<light|dark>.png`: a prompt with the cursor after it, per shape, focused in a key-looking
///   window, blink off (steady: the blink phase would otherwise depend on timing); `-hollow` is the block with another
///   first responder (L3);
/// - `cursor-settings-terminal-<size>-<language>-<light|dark>.png`: the whole Settings → Terminal pane at Small and
///   Extra Large, English and Vietnamese; `cursor-settings-terminal-underline-…` with Underline chosen (the preview's
///   cursor follows).
/// Kite Sky. Fakes only; terminals are real views that never start (no shell), captured through the grid's own
/// `draw(_:)` (`TerminalGridCapture`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalCursorSnapshotTests {
    private enum Look: String, CaseIterable {
        case block, bar, underline, hollow

        var setting: TerminalCursorSetting {
            switch self {
            case .block, .hollow: TerminalCursorSetting(shape: .block, blinks: false)
            case .bar: TerminalCursorSetting(shape: .bar, blinks: false)
            case .underline: TerminalCursorSetting(shape: .underline, blinks: false)
            }
        }
    }

    private static let terminalSize = NSRect(x: 0, y: 0, width: 420, height: 72)
    private static let prompt = "\u{1B}[1;32muser@mac\u{1B}[0m \u{1B}[1;34m~/Developer/Kite\u{1B}[0m % "
    private static let paneHeight: CGFloat = 1100
    private static let paneSizes: [UITextSize] = [.small, .extraLarge]
    nonisolated static let languages = ["en", "vi"]

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func shapes() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            for look in Look.allCases {
                let image = try await capture(look: look, appearance: appearance)
                let name = "cursor-kite-\(look.rawValue)-\(appearanceName).png"
                try SnapshotRenderer.write(image, to: directory.appending(path: name))
            }
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: TerminalCursorSnapshotTests.self)
            .languages(TerminalCursorSnapshotTests.languages)
    )
    func settingsPane(language: String) async throws {
        let matrix = RenderMatrix(suite: Self.self).with(language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            for size in matrix.with(appearance: appearance).sizes(Self.paneSizes) {
                let name = "cursor-settings-terminal-\(size.rawValue)-\(language)"
                try await renderPane(name, size: size, language: language, appearance: (appearanceName, appearance))
            }
            try await renderPane(
                "cursor-settings-terminal-underline-medium-\(language)", size: .medium, language: language,
                appearance: (appearanceName, appearance), shape: .underline
            )
        }
    }

    private func renderPane(
        _ name: String,
        size: UITextSize,
        language: String,
        appearance: (name: String, value: NSAppearance.Name),
        shape: TerminalCursorShape = .block
    ) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let store = FakeSettingsStore()
        store.set(shape, for: AppSettings.terminalCursorShape)
        let settings = TextSizeSnapshotTests.theme(size, store: store)
        let view = TerminalSettingsView(
            viewModel: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister())
        )
        .padding(Layout.panelGutter)
        .background { ShellGlassBackground() }
        .appTheme(settings)
        .environment(TerminalEngineSettingsViewModel(store: store))
        .environment(\.locale, Locale(identifier: language))
        let paneSize = NSSize(width: size.scale.length(Layout.settingsWindowWidth), height: Self.paneHeight)
        let window = SnapshotRenderer.window(with: view, appearance: appearance.value, size: paneSize)
        defer { window.close() }
        try await SnapshotRenderer.render(window, name: name, appearance: appearance.name, in: directory)
    }

    /// The real view showing `prompt` with `look`'s cursor, captured alone.
    private func capture(look: Look, appearance: NSAppearance.Name) async throws -> NSBitmapImageRep {
        let theme = try KiteTheme.terminalTheme(for: .kiteSky, appearance: #require(NSAppearance(named: appearance)))
        let configuration = TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: Layout.terminalDefaultFontSize,
            theme: theme,
            cursor: look.setting
        )
        let loggers = LoggerFactory(subsystem: "KiteSnapshots")
        let made = KiteTerminalSessionProvider(loggerFactory: loggers).makeSession(configuration: configuration)
        let session = try #require(made as? KiteTerminalSession)
        let view = session.gridView
        let window = KeyAppearanceWindow(
            contentRect: Self.terminalSize, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: appearance)
        window.contentView = view
        defer { window.contentView = nil }
        window.makeFirstResponder(view)
        feedPrompt(into: session)
        if look == .hollow {
            window.makeFirstResponder(nil)
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.displayIfNeeded()
        view.renderNextFrame()
        // The grid's own `draw(_:)` (`TerminalGridCapture`); with blink off the cursor is in that content.
        return try TerminalGridCapture.drawDirectly(view)
    }

    private func feedPrompt(into session: KiteTerminalSession) {
        session.engine.feed(Array(Self.prompt.utf8))
        session.gridView.renderNextFrame()
    }
}
