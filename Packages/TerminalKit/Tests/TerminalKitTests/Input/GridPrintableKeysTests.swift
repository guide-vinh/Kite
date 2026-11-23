import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// KX-PW: every printable key of a US/ABC layout, with and without Shift, through the REAL `keyDown` path of both
/// engines, sends exactly the UTF-8 of the text the key produces (what a passphrase prompt must receive).
@MainActor
@Suite(.mainActorHeavy)
struct GridPrintableKeysTests {
    /// (key code, unshifted text, shifted text) of the US ANSI layout.
    nonisolated static let usKeys: [(UInt16, String, String)] = [
        (0, "a", "A"), (11, "b", "B"), (8, "c", "C"), (2, "d", "D"), (14, "e", "E"), (3, "f", "F"),
        (5, "g", "G"), (4, "h", "H"), (34, "i", "I"), (38, "j", "J"), (40, "k", "K"), (37, "l", "L"),
        (46, "m", "M"), (45, "n", "N"), (31, "o", "O"), (35, "p", "P"), (12, "q", "Q"), (15, "r", "R"),
        (1, "s", "S"), (17, "t", "T"), (32, "u", "U"), (9, "v", "V"), (13, "w", "W"), (7, "x", "X"),
        (16, "y", "Y"), (6, "z", "Z"),
        (18, "1", "!"), (19, "2", "@"), (20, "3", "#"), (21, "4", "$"), (23, "5", "%"), (22, "6", "^"),
        (26, "7", "&"), (28, "8", "*"), (25, "9", "("), (29, "0", ")"), (27, "-", "_"), (24, "=", "+"),
        (33, "[", "{"), (30, "]", "}"), (42, "\\", "|"), (41, ";", ":"), (39, "'", "\""), (43, ",", "<"),
        (47, ".", ">"), (44, "/", "?"), (50, "`", "~"), (49, " ", " "),
    ]

    static func typed(_ shifted: Bool) -> [(UInt16, String, NSEvent.ModifierFlags)] {
        usKeys.map { ($0.0, shifted ? $0.2 : $0.1, shifted ? .shift : []) }
    }

    @Test(arguments: [false, true])
    func kiteEngineSendsTheTextOfEveryPrintableKey(shifted: Bool) throws {
        let harness = try GridInputHarness()
        var expected: [UInt8] = []
        for (code, text, flags) in Self.typed(shifted) {
            try harness.keyDown(text, ignoring: text.lowercased(), keyCode: code, modifiers: flags)
            expected += Array(text.utf8)
        }
        #expect(harness.bytes == expected)
    }

    @Test(arguments: [false, true])
    func swiftTermSendsTheTextOfEveryPrintableKey(shifted: Bool) throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        var expected: [UInt8] = []
        for (code, text, flags) in Self.typed(shifted) {
            try harness.keyDown(text, keyCode: code, modifiers: flags)
            expected += Array(text.utf8)
        }
        #expect(harness.bytes == expected)
    }
}
