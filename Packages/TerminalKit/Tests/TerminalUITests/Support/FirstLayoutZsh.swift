import AppKit
import CoreKit
import Foundation
import SwiftUI
@testable import TerminalKit
import TerminalUI

/// A Kite surface on the system zsh in a real window (brief G1-B1): the demo's flow, where the session starts before
/// SwiftUI places its view. zsh reads only `/etc` and the temporary `ZDOTDIR`'s `.zshrc` (the prompt), never the
/// developer's own files. The window is never ordered on screen; it is closed by `close()`.
@MainActor
final class FirstLayoutZsh {
    /// The demo's window size and font size.
    static let windowSize = NSSize(width: 720, height: 440)
    static let fontSize = 13.0
    /// The larger font of the live font change (fewer columns, so the screen reflows).
    static let largerFontSize = 19.0
    static let shellTimeout: Duration = .seconds(30)
    static let readLines = 200
    static let readBytes = 64 * 1024
    /// The system zsh: part of macOS, not of the developer's setup.
    static let zsh = URL(filePath: "/bin/zsh", directoryHint: .notDirectory)

    let surface: TerminalSurface
    let folder: URL
    private let host: SurfaceFakeHost
    private let window: NSWindow

    /// - Parameter prompt: the `PROMPT` the `.zshrc` sets (with `promptsubst`, so `$(…)` and `${…}` run per prompt).
    init(prompt: String) throws {
        folder = FileManager.default.temporaryDirectory
            .appending(path: "first-layout-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let rc = "setopt promptsubst\nPROMPT='\(prompt)'\n"
        try rc.write(to: folder.appending(path: ".zshrc"), atomically: true, encoding: .utf8)
        let folderPath = folder.path(percentEncoded: false)
        let variables = ["HOME": folderPath, "ZDOTDIR": folderPath, "PATH": "/usr/bin:/bin"]
        let environment = ShellEnvironment(shell: Self.zsh, variables: variables, source: .loginShell)
        host = SurfaceFakeHost(environment: environment)
        let font = NSFont.monospacedSystemFont(ofSize: Self.fontSize, weight: .regular)
        host.appearance = TerminalAppearance(fontName: font.fontName, fontSize: Self.fontSize)
        var configuration = TerminalEmbedConfiguration(loggerSubsystem: "FirstLayoutZsh", workingDirectory: folder)
        configuration.engine = .kite
        surface = TerminalSurface(configuration: configuration, host: host)
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.windowSize), styleMask: [.titled, .resizable],
            backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        let content = TerminalSurfaceView(surface: surface, isFocused: .constant(false))
        window.contentView = NSHostingView(rootView: content)
        window.layoutIfNeeded()
    }

    /// Starts the shell and returns its Kite session once the surface made it.
    func start() async -> KiteTerminalSession? {
        surface.start()
        _ = await waitUntil(timeout: Self.shellTimeout) { surface.session != nil }
        window.layoutIfNeeded()
        return surface.session as? KiteTerminalSession
    }

    /// The screen's text (soft-wrapped rows joined) once it holds `marker`, else `nil` within the timeout.
    func text(containing marker: String, in session: KiteTerminalSession) async -> String? {
        var text = ""
        let shown = await waitUntil(timeout: Self.shellTimeout) {
            window.layoutIfNeeded()
            text = await Self.text(of: session)
            return text.contains(marker)
        }
        return shown ? text : nil
    }

    /// The screen's text now, soft-wrapped rows joined.
    static func text(of session: KiteTerminalSession) async -> String {
        await session.scrollbackText(maxLines: readLines, maxBytes: readBytes)
    }

    /// The live font change of the demo's Larger Text button.
    func enlargeFont() {
        var appearance = host.appearance
        appearance.fontSize = Self.largerFontSize
        surface.apply(appearance)
        window.layoutIfNeeded()
    }

    /// The PTY's window size as the kernel has it (`TIOCGWINSZ` on the master): "rows columns".
    static func ptySize(of session: KiteTerminalSession) -> String? {
        let size = try? session.terminal?.master.withOpenDescriptor { descriptor in
            var size = winsize()
            return ioctl(descriptor, TIOCGWINSZ, &size) == 0 ? "\(size.ws_row) \(size.ws_col)" : nil
        }
        return size ?? nil
    }

    static func engineGrid(of session: KiteTerminalSession) -> String {
        let grid = session.engine.gridSize
        return "\(grid.rows) \(grid.columns)"
    }

    func close() {
        surface.terminate()
        window.close()
        // Best effort: a leftover temporary folder is harmless.
        try? FileManager.default.removeItem(at: folder)
    }
}
