import AppKit
import CoreKit
@testable import Kite
import SwiftTerm
import SwiftUI
@testable import TerminalKit
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for brief 50 W3, the cursor:
/// - `cursor-<engine>-<shape>-<light|dark>.png`: a prompt with the cursor after it, per engine (SwiftTerm, Kite) and
///   shape, focused in a key-looking window, blink off (steady: the Kite engine's blink phase would otherwise depend on
///   timing); `-hollow` is the block with another first responder (L3);
/// - `cursor-settings-terminal-<size>-<language>-<light|dark>.png`: the whole Settings → Terminal pane at Small and
///   Extra Large, English and Vietnamese; `cursor-settings-terminal-underline-…` with Underline chosen (the preview's
///   cursor follows).
/// Kite Sky. Fakes only; terminals are real views that never start (no shell). SwiftTerm is captured with its caret
/// (`TerminalViewCapture`), Kite's view through its own `draw(_:)`.
@MainActor
struct TerminalCursorSnapshotTests {
    enum Engine: String, CaseIterable, Sendable {
        case swiftTerm = "swiftterm"
        case kite
    }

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

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Engine.allCases)
    func shapes(engine: Engine) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            for look in Look.allCases {
                let image = try await capture(engine: engine, look: look, appearance: appearance)
                let name = "cursor-\(engine.rawValue)-\(look.rawValue)-\(appearanceName).png"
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

    /// The engine's real view showing `prompt` with `look`'s cursor, captured alone (with SwiftTerm's caret layer).
    private func capture(
        engine: Engine, look: Look, appearance: NSAppearance.Name
    ) async throws -> NSBitmapImageRep {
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
        let session: any TerminalSession = switch engine {
        case .swiftTerm: SwiftTermSessionProvider(loggerFactory: loggers).makeSession(configuration: configuration)
        case .kite: KiteTerminalSessionProvider(loggerFactory: loggers).makeSession(configuration: configuration)
        }
        let view = try #require(session.view as? NSView)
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
        if let kite = session as? KiteTerminalSession {
            kite.gridView.renderNextFrame()
            return try Self.drawDirectly(kite.gridView)
        }
        return try #require(TerminalViewCapture.captureAlone(view))
    }

    /// The Kite view's own `draw(_:)` (AppKit's display cycle and `cacheDisplay` use its layer surfaces instead, which
    /// cannot be read back), into a flipped bitmap at 2×. With blink off the cursor is in that content.
    private static func drawDirectly(_ view: TerminalGridView) throws -> NSBitmapImageRep {
        let scale: CGFloat = 2
        let width = Int(view.bounds.width * scale), height = Int(view.bounds.height * scale)
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        view.draw(view.bounds)
        NSGraphicsContext.restoreGraphicsState()
        return try NSBitmapImageRep(cgImage: #require(context.makeImage()))
    }

    private func feedPrompt(into session: any TerminalSession) {
        if let kite = session as? KiteTerminalSession {
            kite.engine.feed(Array(Self.prompt.utf8))
            kite.gridView.renderNextFrame()
        } else {
            (session.view as? TerminalView)?.feed(text: Self.prompt)
        }
    }
}
