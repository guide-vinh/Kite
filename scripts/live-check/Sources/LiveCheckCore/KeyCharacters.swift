import Foundation

/// The characters an `NSEvent` of a key stroke carries on a US layout, for the copy's command channel (`CopyHook`):
/// `withModifiers` (⌃ turns a letter into its control character, ⇧ makes it upper case) and `ignoring` (the key
/// without modifiers, what the app's keymap compares). Function keys use AppKit's private-use characters
/// (`NSHomeFunctionKey` …). `nil` for a key the table does not know.
public enum KeyCharacters {
    public struct Pair: Sendable, Equatable {
        public let withModifiers: String
        public let ignoring: String

        public init(withModifiers: String, ignoring: String) {
            self.withModifiers = withModifiers
            self.ignoring = ignoring
        }
    }

    public static func characters(for stroke: KeyStroke) -> Pair? {
        guard let base = base[stroke.key] else { return nil }
        let ignoring = String(base)
        if stroke.modifiers.contains(.control), let ascii = base.asciiValue, base.isLetter {
            let control = Character(UnicodeScalar(ascii & controlMask))
            return Pair(withModifiers: String(control), ignoring: ignoring)
        }
        let shown = stroke.modifiers.contains(.shift) ? ignoring.uppercased() : ignoring
        return Pair(withModifiers: shown, ignoring: ignoring)
    }

    /// A letter's control character keeps its low five bits (⌃C = U+0003).
    private static let controlMask: UInt8 = 0x1F

    private static let base: [KeyCode: Character] = letters.merging(others) { first, _ in first }

    private static let letters: [KeyCode: Character] = [
        .a: "a", .b: "b", .c: "c", .d: "d", .e: "e", .f: "f", .g: "g", .h: "h", .i: "i", .j: "j", .k: "k",
        .l: "l", .m: "m", .n: "n", .o: "o", .p: "p", .q: "q", .r: "r", .s: "s", .t: "t", .u: "u", .v: "v",
        .w: "w", .x: "x", .y: "y", .z: "z",
        .zero: "0", .one: "1", .two: "2", .three: "3", .four: "4", .five: "5", .six: "6", .seven: "7",
        .eight: "8", .nine: "9",
    ]

    private static let others: [KeyCode: Character] = [
        .equal: "=", .minus: "-", .rightBracket: "]", .leftBracket: "[", .quote: "'", .semicolon: ";",
        .backslash: "\\", .comma: ",", .slash: "/", .period: ".", .grave: "`", .space: " ",
        .returnKey: "\r", .tab: "\t", .delete: "\u{7F}", .escape: "\u{1B}",
        .upArrow: "\u{F700}", .downArrow: "\u{F701}", .leftArrow: "\u{F702}", .rightArrow: "\u{F703}",
        .f1: "\u{F704}", .f2: "\u{F705}", .f3: "\u{F706}", .f4: "\u{F707}",
        .forwardDelete: "\u{F728}", .f6: "\u{F709}", .home: "\u{F729}", .end: "\u{F72B}", .pageUp: "\u{F72C}",
        .pageDown: "\u{F72D}",
    ]
}
