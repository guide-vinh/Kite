import AppKit
import CoreKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// Drives the REAL session view (`SwiftTermSession.terminalView`) inside a window, as first responder, and records
/// every byte it would write to the pty. No process is started: the session's delegate proxy forwards `send` to a
/// recording spy instead of the view, so production code paths (keyDown → interpretKeyEvents → NSTextInputClient)
/// run unchanged.
@MainActor
final class TerminalInputHarness {
    static let frame = NSRect(x: 0, y: 0, width: 640, height: 240)
    static let escape: UInt8 = 0x1B
    static let delete: UInt8 = 0x7F

    let session: SwiftTermSession
    let window: NSWindow
    private let spy = SpyTerminalDelegate()

    var view: LocalProcessTerminalView {
        session.terminalView
    }

    var bytes: [UInt8] {
        spy.sentBytes
    }

    init(mode: TerminalKeyboardMode) throws {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell()
        )
        session = TerminalTestSupport.makeSession(configuration)
        session.delegateProxy.target = spy
        _ = NSApplication.shared
        window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = session.terminalView
        window.makeFirstResponder(session.terminalView)
        if let push = mode.pushSequence {
            feed(push)
        }
    }

    deinit {
        MainActor.assumeIsolated {
            window.orderOut(nil)
        }
    }

    func feed(_ text: String) {
        view.feed(text: text)
    }

    /// A key-down event shaped like OpenKey's synthetic CGEvent: virtual key code 0 unless given, and
    /// `characters` == `charactersIgnoringModifiers` == the replacement string (verified with
    /// `NSEvent(cgEvent:)` on this machine, see the step 10 report).
    func keyDown(_ text: String, keyCode: UInt16 = 0, modifiers: NSEvent.ModifierFlags = []) throws {
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: text,
            charactersIgnoringModifiers: text,
            isARepeat: false,
            keyCode: keyCode
        ))
        view.keyDown(with: event)
    }

    /// The same key-down built the way OpenKey builds it: a `CGEvent` (never posted) with
    /// `keyboardSetUnicodeString`, converted by AppKit (`NSEvent(cgEvent:)`), then delivered to `keyDown`.
    func cgKeyDown(_ text: String, keyCode: UInt16 = 0, flags: CGEventFlags = []) throws {
        let cgEvent = try #require(CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true))
        let units = Array(text.utf16)
        if !units.isEmpty {
            cgEvent.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        }
        cgEvent.flags = flags
        let event = try #require(NSEvent(cgEvent: cgEvent))
        view.keyDown(with: event)
    }

    /// OpenKey's Backspace: virtual key 51, characters U+007F.
    func backspace(count: Int = 1) throws {
        for _ in 0 ..< count {
            try keyDown(TerminalInputHarness.deleteCharacter, keyCode: TerminalInputHarness.deleteKeyCode)
        }
    }

    /// Delivers OpenKey-style steps, building every event with `builder`.
    func play(_ steps: [OpenKeyStep], builder: KeyEventBuilder) throws {
        for step in steps {
            switch step {
            case let .physical(text, keyCode):
                try deliver(text, keyCode: keyCode, builder: builder)
            case let .synthetic(text):
                try deliver(text, keyCode: 0, builder: builder)
            case let .backspace(count):
                for _ in 0 ..< count {
                    try deliver(Self.deleteCharacter, keyCode: Self.deleteKeyCode, builder: builder)
                }
            }
        }
    }

    private func deliver(_ text: String, keyCode: UInt16, builder: KeyEventBuilder) throws {
        switch builder {
        case .appKit:
            try keyDown(text, keyCode: keyCode)
        case .coreGraphics:
            // Always with the Unicode string set: a posted event gets it from the window server's layout
            // translation, but an in-process `NSEvent(cgEvent:)` without it is swallowed by the text input
            // context for EVERY key (even "s"), which a real keyboard never does (see the step 10 report).
            try cgKeyDown(text, keyCode: keyCode)
        }
    }

    /// Echoes the sent bytes through a ZLE-like line editor into the terminal, then returns row 0 of the screen
    /// (trailing blanks dropped, one `Character` per cell).
    func echoedScreenLine() -> (editor: String, screen: String) {
        var editor = LineEditorEcho()
        feed(editor.consume(bytes))
        let terminal = view.getTerminal()
        var cells: [Character] = []
        for column in 0 ..< terminal.cols {
            cells.append(terminal.getCharacter(col: column, row: 0) ?? " ")
        }
        let screen = String(cells).replacingOccurrences(of: "\u{0}", with: " ")
        return (String(editor.line), String(screen.reversed().drop { $0 == " " || $0 == "\u{0}" }.reversed()))
    }

    static let deleteKeyCode: UInt16 = 51
    static let deleteCharacter = "\u{7F}"
}
