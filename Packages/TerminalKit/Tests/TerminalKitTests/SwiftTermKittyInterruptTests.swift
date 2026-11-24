import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Step 50 x1a2 (kitty flags risk): on a real pty, a program in cooked mode (`stty isig`) pushes kitty keyboard flags
/// through its OUTPUT (the path a TUI takes: pty → `KiteTerminalView.dataReceived`) and then runs `sleep`. A real
/// Control-C key-down must still reach the line discipline as 0x03, so SIGINT ends `sleep`. A `CSI 99;5u` (SwiftTerm's
/// kitty encoding of Control-C, measured in `SwiftTermKittyControlCTests`) would not. `sh` from the system default
/// PATH in a temp HOME, ended by the test.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct SwiftTermKittyInterruptTests {
    private enum Constants {
        /// Still runs while the test looks at it, under any load (`runningCommandSeconds`); the test ends it.
        static let sleepSeconds = TerminalTestSupport.runningCommandSeconds
        /// Split by the shell's quotes so the echoed command line never shows it.
        static let readyMarker = "KITE-PUSHED"
        static let readyCommand = "printf 'KITE-''PUSHED\\n'"
    }

    private func pushCommand(_ flags: Int) -> String {
        "stty isig; printf '\\033[>\(flags)u'; \(Constants.readyCommand); sleep \(Constants.sleepSeconds)\n"
    }

    private func screenText(_ view: KiteTerminalView) -> String {
        let terminal = view.getTerminal()
        return (0 ..< terminal.rows).map { row in
            String((0 ..< terminal.cols).map { terminal.getCharacter(col: $0, row: row) ?? " " })
        }.joined(separator: "\n")
    }

    private func waitForActivity(
        _ expected: TerminalForegroundActivity, of session: SwiftTermSession
    ) async throws -> Bool {
        let outcome = try await SwiftTermActivityWait.wait(for: expected, of: session)
        #expect(outcome.matched, "\(outcome.detail)")
        return outcome.matched
    }

    @Test(arguments: [1, 5, 31])
    func controlCInterruptsACookedModeChildAfterAKittyPush(flags: Int) async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        let window = NSWindow(
            contentRect: TerminalInputHarness.frame, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        window.makeFirstResponder(session.terminalView)
        defer { window.orderOut(nil) }
        try session.start()
        defer { session.terminate() }

        session.terminalView.send(txt: pushCommand(flags))
        #expect(try await TerminalTestSupport.waitUntil { screenText(session.terminalView)
                .contains(Constants.readyMarker)
        })
        #expect(try await waitForActivity(.running(processNames: ["sleep"]), of: session))
        #expect(session.terminalView.getTerminal().keyboardEnhancementFlags.isEmpty, "flags \(flags) applied")

        try session.terminalView.keyDown(with: SwiftTermKittyControlCTests.controlC(in: window))
        #expect(try await waitForActivity(.idle, of: session), "flags \(flags): SIGINT did not reach sleep")
    }
}
