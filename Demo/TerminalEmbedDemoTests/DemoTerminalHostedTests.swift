import AppKit
import CoreKit
import Foundation
import SwiftUI
import TerminalUI
import Testing

/// TEMB step 6, the hosted proof: the demo's window content with `DemoHost` runs a real shell (the user's login shell,
/// resolved as the demo does) in a temporary folder, echoes a nonce, and follows a live font change through
/// `TerminalSurface.apply(_:)` (the pty's columns shrink), on both engines. It also writes PNGs of the window content
/// and of the terminal view, light and dark, to `KITE_DEMO_SNAPSHOT_DIR` (xcodebuild:
/// `TEST_RUNNER_KITE_DEMO_SNAPSHOT_DIR`), else to a temporary folder. The window shows on screen briefly
/// (`DemoTestWindow`). No wall-clock budget is asserted: the timeouts only bound a hung shell.
@MainActor
@Suite(.serialized)
struct DemoTerminalHostedTests {
    @Test(.enabled(if: DemoHost.userShell() != nil, "needs a login shell"))
    func theDemoWindowRunsAShellAndFollowsALiveFontChange() async throws {
        let folder = try DemoTestWindow.makeTemporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) } // Best effort: a leftover temp folder is harmless.
        for engine in TerminalSurfaceEngine.allCases {
            for appearance in DemoTestWindow.appearances {
                try await prove(engine: engine, appearance: appearance, in: folder)
            }
        }
    }

    /// One demo window on `engine` in `appearance`: the shell runs, echoes, follows the font change; PNGs written.
    private func prove(
        engine: TerminalSurfaceEngine, appearance: (label: String, name: NSAppearance.Name), in folder: URL
    ) async throws {
        let terminal = DemoTerminal(workingDirectory: folder, engine: engine)
        let window = DemoTestWindow(terminal: terminal, appearance: appearance.name)
        terminal.surface.start()
        let session = try #require(await DemoTestWindow.session(of: terminal))
        #expect(await window.waitUntilShown { terminal.surface.hostedView }, "the terminal view is in the window")

        let nonce = "kite" + UUID().uuidString.prefix(DemoTestWindow.nonceLength)
        // Typed as two quoted halves: only the shell's output holds the nonce in one piece.
        let split = DemoTestWindow.nonceSplit
        let echo = "echo \"\(nonce.prefix(split))\"\"\(nonce.dropFirst(split))\""
        #expect(await DemoTestWindow.type(echo, until: nonce, in: session), "the shell echoed the nonce")

        let before = try #require(await DemoTestWindow.columns(of: session, marker: "before"))
        terminal.changeFontSize(by: DemoTestWindow.fontSteps)
        let larger = DemoLayout.defaultFontSize + Double(DemoTestWindow.fontSteps) * DemoLayout.fontSizeStep
        #expect(terminal.fontSize == larger)
        window.layOut()
        let after = try #require(await DemoTestWindow.columns(of: session, marker: "after"))
        #expect(after < before, "a larger font gives fewer columns (before \(before), after \(after))")

        let terminalView = try #require(terminal.surface.hostedView)
        let name = "terminal-embed-demo-\(engine)-\(appearance.label)"
        if engine == .kite {
            // The Kite grid is found, so the PNGs draw it (`TerminalGridCapture`).
            #expect(
                !TerminalGridCapture.gridViews(under: terminalView).isEmpty, "no Kite grid in \(type(of: terminalView))"
            )
        }
        let capture = try await window.writePNGs(named: name, terminal: terminalView)
        try DemoCaptureChecks.expectTerminalLook(
            of: terminalView, in: capture, appearance: appearance.name, label: name
        )
        terminal.surface.terminate()
        window.close()
    }
}
