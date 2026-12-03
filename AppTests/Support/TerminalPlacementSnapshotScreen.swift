import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
@testable import TerminalKit
import Testing

/// A real (never started) SwiftTerm view showing invented shell output, for TERMTAB's renders: the editor area's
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

    private static let logger = Logger(subsystem: "kite.tests", category: "TerminalPlacementSnapshotScreen")
    private let session: SwiftTermSession
    private let text: String
    let view: KiteTerminalView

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
        session = SwiftTermSession(
            configuration: configuration,
            logger: Self.logger,
            locale: Locale(identifier: "en_US")
        )
        view = session.terminalView
    }

    /// A fake session titled `title` whose view is this screen's terminal view.
    func fakeSession(title: String) -> FakeTerminalSession {
        FakeTerminalSession(title: title, view: view)
    }

    /// Shows the output (once the view has its size in the window).
    func feed() {
        view.feed(text: text)
    }
}
