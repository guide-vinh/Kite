/// Step 10 "Brief sequences" rows (report 10; `TerminalTextInputSequenceTests`) whose bytes do not depend on the
/// keyboard mode, transcribed with literal bytes. Key codes are the ones step 10 used: `OpenKeyPushSequences.physical`
/// gives 0 for letters missing from its table ("a", "e"); `keyDown(_:)` without a key code is key 0 (synthetic here).
public extension IMESequenceFixture {
    static let briefSequences: [IMEBriefSequence] = [
        IMEBriefSequence(
            "brief.asciiAB",
            .steps([.physical("a", keyCode: 0), .physical("b", keyCode: 11)]),
            [0x61, 0x62]
        ),
        IMEBriefSequence(
            "brief.telexAA",
            .steps([.physical("a", keyCode: 0), .backspace(1), .synthetic("â")]),
            [0x61, 0x7F, 0xC3, 0xA2]
        ),
        IMEBriefSequence(
            "brief.tieengs.plain",
            .steps([
                .physical("t", keyCode: 17), .physical("i", keyCode: 34), .physical("e", keyCode: 0),
                .backspace(1), .synthetic("ê"), .physical("n", keyCode: 45), .physical("g", keyCode: 5),
                .backspace(3), .synthetic("ếng"),
            ]),
            [0x74, 0x69, 0x65, 0x7F, 0xC3, 0xAA, 0x6E, 0x67, 0x7F, 0x7F, 0x7F, 0xE1, 0xBA, 0xBF, 0x6E, 0x67]
        ),
        IMEBriefSequence(
            "brief.tieengs.fixBrowser",
            .steps([
                .physical("t", keyCode: 17), .physical("i", keyCode: 34), .physical("e", keyCode: 0),
                .synthetic("\u{202F}"), .backspace(2), .synthetic("ê"),
                .physical("n", keyCode: 45), .physical("g", keyCode: 5),
                .synthetic("\u{202F}"), .backspace(4), .synthetic("ếng"),
            ]),
            [
                0x74, 0x69, 0x65, 0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0xC3, 0xAA, 0x6E, 0x67,
                0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0x7F, 0x7F, 0xE1, 0xBA, 0xBF, 0x6E, 0x67,
            ]
        ),
        IMEBriefSequence("brief.multiCharacterOneEvent", .steps([.synthetic("iế")]), [0x69, 0xE1, 0xBA, 0xBF]),
        IMEBriefSequence("brief.shiftUppercase", .shiftedKey("Ế"), [0xE1, 0xBA, 0xBE]),
        IMEBriefSequence(
            "brief.decomposedAsIs",
            .steps([.synthetic("e\u{0302}\u{0301}")]),
            [0x65, 0xCC, 0x82, 0xCC, 0x81]
        ),
        IMEBriefSequence("brief.markedTextCommit", .markedTextCommit(marked: ["a", "â"], commit: "â"), [0xC3, 0xA2]),
        IMEBriefSequence("brief.attributedInsert", .attributedInsert("ế"), [0xE1, 0xBA, 0xBF]),
        IMEBriefSequence(
            "brief.pressAndHold",
            .pressAndHold(typed: "a", replacement: "â"),
            [0x61, 0x7F, 0xC3, 0xA2]
        ),
    ]
}
