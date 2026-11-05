import AppKit
@testable import TerminalKit
import Testing

/// Shared content and events of the T12 link tests (brief T12 B tests 1–3). Row 0 holds an OSC 8 link on "docs"
/// (columns 0–3) and a detected URL at columns 13–36 (the trailing "." is not part of it).
@MainActor
enum LinkTestContent {
    static let osc8URI = "https://kite.example/osc"
    static let detectedURI = "https://example.com/path"
    static let osc8Columns = 0 ..< 4
    static let detectedColumns = 13 ..< 37
    static let line = "\u{1B}]8;;\(osc8URI)\u{1B}\\docs\u{1B}]8;;\u{1B}\\ and see \(detectedURI).\r\n"

    /// An OSC 8 link with `uri` on the text `text`, then CR LF.
    static func osc8(_ uri: String, text: String = "link") -> String {
        "\u{1B}]8;;\(uri)\u{1B}\\\(text)\u{1B}]8;;\u{1B}\\\r\n"
    }

    /// Moves the pointer to the middle-ish of cell (`column`, `row`), with or without ⌘.
    static func move(_ harness: GridMouseHarness, column: Double, row: Double, command: Bool) throws {
        try harness.view.mouseMoved(with: harness.mouseEvent(
            .mouseMoved, column: column, row: row, modifiers: command ? .command : []
        ))
    }

    /// A modifier change (⌘ pressed or released) with the pointer where it is.
    static func flags(_ harness: GridMouseHarness, command: Bool) throws {
        let event = try #require(NSEvent.keyEvent(
            with: .flagsChanged,
            location: .zero,
            modifierFlags: command ? .command : [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: harness.window.windowNumber,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: commandKeyCode
        ))
        harness.view.flagsChanged(with: event)
    }

    /// The left ⌘ key's virtual key code.
    static let commandKeyCode: UInt16 = 55
}
