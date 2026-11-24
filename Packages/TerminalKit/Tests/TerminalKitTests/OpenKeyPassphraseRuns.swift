import TerminalInputFixtures
import Testing

/// KX-PW: what an OpenKey-style event-tap typing app in Vietnamese (Telex) mode hands the app while a user types
/// ASCII text such as a passphrase. Plain letters pass as physical keys; a key that changes the text on screen is
/// swallowed and replaced by N Backspaces (key 51) plus one synthetic Unicode-string event (key 0); FixRecommendBrowser
/// first posts U+202F and one extra Backspace. Modelled on OpenKey's Telex rules, not captured from OpenKey itself.
enum OpenKeyPassphraseRuns {
    struct Run: Sendable, CustomTestStringConvertible {
        let name: String
        /// The keys the user pressed.
        let typed: String
        /// The text a correct terminal's program reads (Telex applied).
        let result: String
        let steps: [IMEStep]

        var testDescription: String {
            name
        }

        /// Text as UTF-8, each Backspace as DEL.
        var bytes: [UInt8] {
            steps.flatMap { step -> [UInt8] in
                switch step {
                case let .physical(text, _), let .synthetic(text): Array(text.utf8)
                case let .backspace(count): Array(repeating: VietnameseTypingFixture.delete, count: count)
                }
            }
        }
    }

    enum Part {
        case keys(String)
        case replace(Int, String)
    }

    static let table: [(name: String, typed: String, result: String, parts: [Part])] = [
        ("aa", "aa", "â", [.keys("a"), .replace(1, "â")]),
        ("aaa.undo", "aaa", "aa", [.keys("a"), .replace(1, "â"), .replace(1, "aa")]),
        ("dd", "dd", "đ", [.keys("d"), .replace(1, "đ")]),
        ("uw", "uw", "ư", [.keys("u"), .replace(1, "ư")]),
        ("ow", "ow", "ơ", [.keys("o"), .replace(1, "ơ")]),
        ("as", "as", "á", [.keys("a"), .replace(1, "á")]),
        ("ass.undo", "ass", "as", [.keys("a"), .replace(1, "á"), .replace(1, "as")]),
        ("ddaa.backToBack", "ddaa", "đâ", [.keys("d"), .replace(1, "đ"), .keys("a"), .replace(1, "â")]),
        (
            "passphrase", "mass-door-2024", "mas-dổ-2024",
            [.keys("ma"), .replace(1, "á"), .replace(1, "as"), .keys("-do"), .replace(1, "ô"), .replace(1, "ổ"),
             .keys("-2024")]
        ),
    ]

    static let runs: [Run] = [false, true].flatMap { fixBrowser in
        table.map { row in
            Run(
                name: row.name + (fixBrowser ? ".fixBrowser" : ".plain"),
                typed: row.typed,
                result: row.result,
                steps: steps(row.parts, fixBrowser: fixBrowser)
            )
        }
    }

    /// US ANSI key codes of the characters the runs press.
    static let keyCodes: [Character: UInt16] = Dictionary(
        uniqueKeysWithValues: GridPrintableKeysTests.usKeys.map { (Character($0.1), $0.0) }
    )

    private static func steps(_ parts: [Part], fixBrowser: Bool) -> [IMEStep] {
        parts.flatMap { part -> [IMEStep] in
            switch part {
            case let .keys(text):
                text.map { .physical(String($0), keyCode: keyCodes[$0] ?? 0) }
            case let .replace(count, text):
                fixBrowser
                    ? [.synthetic("\u{202F}"), .backspace(count + 1), .synthetic(text)]
                    : [.backspace(count), .synthetic(text)]
            }
        }
    }
}
