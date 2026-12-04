import AppKit
import CoreKit
import Foundation
@testable import Kite
@testable import TerminalKit
import Testing

/// A real (never started) Kite terminal view showing invented shell output, for TERMTAB's renders: the editor area's
/// terminal must visibly be a terminal. The session is kept here (it owns the view) until the render is done.
@MainActor
final class TerminalPlacementSnapshotScreen {
    static let text = [
        "~/work/lumen % swift build",
        "Building for debugging...",
        "[12/12] Linking LumenCLI",
        "Build complete! (3.42s)",
        "~/work/lumen % git status --short",
        " M Sources/Lumen/GaugeView.swift",
        "?? notes.md",
        "~/work/lumen % ",
    ].joined(separator: "\r\n")

    private let session: KiteTerminalSession
    private let text: String
    let view: NSView

    /// - Parameter text: the output `feed()` shows (the README's Chat render feeds an agent transcript).
    init(theme: ThemeID, appearance: NSAppearance.Name, text: String = TerminalPlacementSnapshotScreen.text) throws {
        self.text = text
        let folder = URL(filePath: "/work/lumen", directoryHint: .isDirectory)
        let configuration = try TerminalConfiguration(
            workingDirectory: folder,
            shellEnvironment: ShellEnvironment(
                shell: folder.appending(path: "zsh", directoryHint: .notDirectory), variables: [:], source: .loginShell
            ),
            fontName: "Menlo", fontSize: 13,
            theme: KiteTheme.terminalTheme(for: theme, appearance: #require(NSAppearance(named: appearance))),
            projectRoot: folder
        )
        let provider = KiteTerminalSessionProvider(loggerFactory: LoggerFactory(subsystem: "kite.tests"))
        session = try #require(provider.makeSession(configuration: configuration) as? KiteTerminalSession)
        view = session.gridView
    }

    /// A fake session titled `title` whose view is this screen's terminal view.
    func fakeSession(title: String) -> FakeTerminalSession {
        FakeTerminalSession(title: title, view: view)
    }

    /// Shows the output (once the view has its size in the window).
    func feed() {
        session.engine.feed(Array(text.utf8))
    }
}
