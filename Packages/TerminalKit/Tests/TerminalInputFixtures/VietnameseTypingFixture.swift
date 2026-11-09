/// Vietnamese words as OpenKey sends them (Telex and VNI): a key that only adds a letter arrives as a physical key;
/// a key that changes what is on screen is swallowed, and OpenKey posts Backspaces for the changed tail and then one
/// synthetic event with the new tail. `fixBrowser` is the FixRecommendBrowser form (U+202F, then one extra Backspace).
///
/// This models OpenKey from step 10's reading of it; it is not a capture of OpenKey itself.
public enum VietnameseTypingFixture {
    /// ASCII DEL, what Backspace sends.
    public static let delete: UInt8 = 0x7F
    private static let narrowNoBreakSpace = "\u{202F}"

    /// The words the brief names, for the input paths that do not depend on the keyboard method.
    public static let words = ["tiếng", "Việt", "người", "đường", "ệ"]

    public static let runs: [VietnameseTypingRun] = [false, true].flatMap { fixBrowser in
        table.map { row in
            VietnameseTypingRun(
                row.name + (fixBrowser ? ".fixBrowser" : ".plain"),
                word: row.word,
                steps: steps(row.parts, fixBrowser: fixBrowser)
            )
        }
    }

    private enum Part {
        case keys(String)
        case replace(Int, String)
    }

    private static let table: [(name: String, word: String, parts: [Part])] = [
        ("telex.tieesng", "tiếng", [.keys("tie"), .replace(1, "ê"), .replace(1, "ế"), .keys("ng")]),
        ("telex.tieengs", "tiếng", [.keys("tie"), .replace(1, "ê"), .keys("ng"), .replace(3, "ếng")]),
        ("telex.Vieejt", "Việt", [.keys("Vie"), .replace(1, "ê"), .replace(1, "ệ"), .keys("t")]),
        ("telex.Vieetj", "Việt", [.keys("Vie"), .replace(1, "ê"), .keys("t"), .replace(2, "ệt")]),
        (
            "telex.nguwowif", "người",
            [.keys("ngu"), .replace(1, "ư"), .keys("o"), .replace(1, "ơ"), .keys("i"), .replace(2, "ời")]
        ),
        (
            "telex.dduwowngf", "đường",
            [
                .keys("d"), .replace(1, "đ"), .keys("u"), .replace(1, "ư"), .keys("o"), .replace(1, "ơ"),
                .keys("ng"), .replace(3, "ờng"),
            ]
        ),
        ("telex.eej", "ệ", [.keys("e"), .replace(1, "ê"), .replace(1, "ệ")]),
        ("vni.tie61ng", "tiếng", [.keys("tie"), .replace(1, "ê"), .replace(1, "ế"), .keys("ng")]),
        ("vni.tie6ng1", "tiếng", [.keys("tie"), .replace(1, "ê"), .keys("ng"), .replace(3, "ếng")]),
        ("vni.Vie65t", "Việt", [.keys("Vie"), .replace(1, "ê"), .replace(1, "ệ"), .keys("t")]),
        (
            "vni.ngu7o7i2", "người",
            [.keys("ngu"), .replace(1, "ư"), .keys("o"), .replace(1, "ơ"), .keys("i"), .replace(2, "ời")]
        ),
        (
            "vni.d9u7o7ng2", "đường",
            [
                .keys("d"), .replace(1, "đ"), .keys("u"), .replace(1, "ư"), .keys("o"), .replace(1, "ơ"),
                .keys("ng"), .replace(3, "ờng"),
            ]
        ),
        ("vni.e65", "ệ", [.keys("e"), .replace(1, "ê"), .replace(1, "ệ")]),
    ]

    /// Physical virtual key codes (ANSI layout) of the letters the runs press.
    private static let keyCodes: [Character: UInt16] = [
        "t": 17, "i": 34, "e": 14, "n": 45, "g": 5, "V": 9, "u": 32, "o": 31, "d": 2,
    ]

    private static func steps(_ parts: [Part], fixBrowser: Bool) -> [IMEStep] {
        parts.flatMap { part -> [IMEStep] in
            switch part {
            case let .keys(text):
                text.map { .physical(String($0), keyCode: keyCodes[$0] ?? 0) }
            case let .replace(count, text):
                fixBrowser
                    ? [.synthetic(narrowNoBreakSpace), .backspace(count + 1), .synthetic(text)]
                    : [.backspace(count), .synthetic(text)]
            }
        }
    }
}
