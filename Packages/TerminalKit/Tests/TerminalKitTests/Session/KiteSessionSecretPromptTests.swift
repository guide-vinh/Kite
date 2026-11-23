import AppKit
import CoreKit
import Foundation
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// KX-PW: a no-echo prompt (`stty -echo`, canonical mode, as `readpassphrase` sets it) on the system `sh` of a Kite
/// session reads exactly what the REAL key path of the view sends (`keyDown` → `interpretKeyEvents` → PTY), with the
/// line discipline's erase applied to each DEL.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct KiteSessionSecretPromptTests {
    private static let returnKeyCode: UInt16 = 36
    private static let readyMarker = "kxpw-ready"

    @Test func noEchoPromptReadsEveryTypedPrintableKey() async throws {
        var expected: [UInt8] = []
        let read = try await Self.readLine { view, window in
            for shifted in [false, true] {
                for (code, text, flags) in GridPrintableKeysTests.typed(shifted) {
                    try view.keyDown(with: Self.event(text, keyCode: code, flags: flags, window: window))
                    expected += Array(text.utf8)
                }
            }
        }
        #expect(read == expected)
    }

    /// A typo corrected with Backspace at the prompt: DEL erases the character, so the line holds the corrected text.
    @Test func backspaceAtTheNoEchoPromptErasesOneCharacter() async throws {
        let read = try await Self.readLine { view, window in
            for (text, code) in [("a", UInt16(0)), ("x", 7), ("\u{7F}", 51), ("b", 11)] {
                try view.keyDown(with: Self.event(text, keyCode: code, flags: [], window: window))
            }
        }
        #expect(read == Array("ab".utf8))
    }

    /// OpenKey in Vietnamese (Telex) mode: the program reads the Telex result, not the keys typed.
    @Test(arguments: OpenKeyPassphraseRuns.runs.filter { $0.name.hasPrefix("passphrase") })
    func noEchoPromptReadsTheTelexResultOfAnOpenKeyRun(run: OpenKeyPassphraseRuns.Run) async throws {
        let read = try await Self.readLine { view, _ in
            let harnessEvents = try Self.events(of: run.steps)
            for event in harnessEvents {
                view.keyDown(with: event)
            }
        }
        #expect(read == Array(run.result.utf8))
        #expect(read != Array(run.typed.utf8))
    }

    /// Runs a no-echo `read` on a fresh session, lets `typeLine` type into the view, presses Return and returns the
    /// bytes the program read.
    private static func readLine(
        _ typeLine: (TerminalGridView, NSWindow) throws -> Void
    ) async throws -> [UInt8] {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: KiteSessionTestSupport.viewSize),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.orderOut(nil) }
        window.contentView = session.gridView
        window.makeFirstResponder(session.gridView)
        try await KiteSessionTestSupport.startAndWait(session)

        let output = directory.appending(path: "line")
        let outputPath = try TerminalTestSupport.physicalPath(of: directory) + "/" + output.lastPathComponent
        let done = outputPath + ".done"
        // The marker is printed by the program, after `stty -echo` took effect, and never typed in one piece.
        KiteSessionTestSupport.type(
            "stty -echo; echo kxpw-\"ready\"; IFS= read -r line; printf '%s' \"$line\" > '\(outputPath)'; "
                + "stty echo; : > '\(done)'",
            into: session
        )
        let ready = try await TerminalTestSupport.waitUntil {
            KiteSessionTestSupport.screenLines(of: session.gridView).contains { $0.hasPrefix(readyMarker) }
        }
        try #require(ready)
        try typeLine(session.gridView, window)
        try session.gridView.keyDown(with: event("\r", keyCode: returnKeyCode, flags: [], window: window))
        let finished = try await TerminalTestSupport.waitUntil {
            FileManager.default.fileExists(atPath: done)
        }
        try #require(finished)
        return try Array(Data(contentsOf: output))
    }

    static func event(
        _ text: String, keyCode: UInt16, flags: NSEvent.ModifierFlags, window: NSWindow
    ) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            characters: text, charactersIgnoringModifiers: text.lowercased(), isARepeat: false, keyCode: keyCode
        ))
    }

    /// OpenKey's events for `steps`, built as `CGEvent`s with the Unicode string (as it posts them).
    private static func events(of steps: [IMEStep]) throws -> [NSEvent] {
        try steps.flatMap { step -> [NSEvent] in
            switch step {
            case let .physical(text, keyCode): try [cgEvent(text, keyCode: keyCode)]
            case let .synthetic(text): try [cgEvent(text, keyCode: 0)]
            case let .backspace(count):
                try Array(
                    repeating: cgEvent(GridInputHarness.deleteCharacter, keyCode: GridInputHarness.deleteKeyCode),
                    count: count
                )
            }
        }
    }

    private static func cgEvent(_ text: String, keyCode: UInt16) throws -> NSEvent {
        let cgEvent = try #require(CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true))
        let units = Array(text.utf16)
        cgEvent.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        return try #require(NSEvent(cgEvent: cgEvent))
    }
}
