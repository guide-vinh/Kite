/// The 8 `git push` runs (4 restore forms × FixRecommendBrowser off/on), transcribed from step 10
/// (`OpenKeyPushSequences.steps`, report 10 "Reproduction matrix"). Physical keys carry their ANSI virtual key codes;
/// "s" is swallowed by OpenKey (Telex turns "pus" into "pú"). Bytes are written out literally.
public extension IMESequenceFixture {
    private static let typed: [IMEStep] = [
        .physical("g", keyCode: 5), .physical("i", keyCode: 34), .physical("t", keyCode: 17),
        .physical(" ", keyCode: 49), .physical("p", keyCode: 35), .physical("u", keyCode: 32),
    ]
    private static let physicalH = IMEStep.physical("h", keyCode: 4)
    private static let physicalSpace = IMEStep.physical(" ", keyCode: 49)
    /// FixRecommendBrowser's U+202F before each replacement.
    private static let narrowNoBreakSpace = IMEStep.synthetic("\u{202F}")

    static let physicalHPlain = IMEPushRun(
        restore: .oneBackspaceThenPhysicalH, fixBrowser: false,
        steps: typed + [.backspace(1), .synthetic("ú"), .backspace(1), .synthetic("us"), physicalH, physicalSpace],
        bytes: [0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0x7F, 0xC3, 0xBA, 0x7F, 0x75, 0x73, 0x68, 0x20]
    )
    static let physicalHFix = IMEPushRun(
        restore: .oneBackspaceThenPhysicalH, fixBrowser: true,
        steps: typed + [
            narrowNoBreakSpace, .backspace(2), .synthetic("ú"),
            narrowNoBreakSpace, .backspace(2), .synthetic("us"), physicalH, physicalSpace,
        ],
        bytes: [
            0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0xC3, 0xBA,
            0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0x75, 0x73, 0x68, 0x20,
        ]
    )
    static let wholeTailPlain = IMEPushRun(
        restore: .oneBackspaceWholeTail, fixBrowser: false,
        steps: typed + [.backspace(1), .synthetic("ú"), .backspace(1), .synthetic("ush"), physicalSpace],
        bytes: [0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0x7F, 0xC3, 0xBA, 0x7F, 0x75, 0x73, 0x68, 0x20]
    )
    static let wholeTailFix = IMEPushRun(
        restore: .oneBackspaceWholeTail, fixBrowser: true,
        steps: typed + [
            narrowNoBreakSpace, .backspace(2), .synthetic("ú"),
            narrowNoBreakSpace, .backspace(2), .synthetic("ush"), physicalSpace,
        ],
        bytes: [
            0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0xC3, 0xBA,
            0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0x75, 0x73, 0x68, 0x20,
        ]
    )
    static let wholeWordPlain = IMEPushRun(
        restore: .twoBackspacesWholeWord, fixBrowser: false,
        steps: typed + [.backspace(1), .synthetic("ú"), .backspace(2), .synthetic("push"), physicalSpace],
        bytes: [0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0x7F, 0xC3, 0xBA, 0x7F, 0x7F, 0x70, 0x75, 0x73, 0x68, 0x20]
    )
    static let wholeWordFix = IMEPushRun(
        restore: .twoBackspacesWholeWord, fixBrowser: true,
        steps: typed + [
            narrowNoBreakSpace, .backspace(2), .synthetic("ú"),
            narrowNoBreakSpace, .backspace(3), .synthetic("push"), physicalSpace,
        ],
        bytes: [
            0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0xC3, 0xBA,
            0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0x7F, 0x70, 0x75, 0x73, 0x68, 0x20,
        ]
    )
    static let perCharacterPlain = IMEPushRun(
        restore: .oneBackspacePerCharacter, fixBrowser: false,
        steps: typed + [
            .backspace(1), .synthetic("ú"), .backspace(1), .synthetic("u"),
            .synthetic("s"), .synthetic("h"), physicalSpace,
        ],
        bytes: [0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0x7F, 0xC3, 0xBA, 0x7F, 0x75, 0x73, 0x68, 0x20]
    )
    static let perCharacterFix = IMEPushRun(
        restore: .oneBackspacePerCharacter, fixBrowser: true,
        steps: typed + [
            narrowNoBreakSpace, .backspace(2), .synthetic("ú"),
            narrowNoBreakSpace, .backspace(2), .synthetic("u"), .synthetic("s"), .synthetic("h"), physicalSpace,
        ],
        bytes: [
            0x67, 0x69, 0x74, 0x20, 0x70, 0x75, 0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0xC3, 0xBA,
            0xE2, 0x80, 0xAF, 0x7F, 0x7F, 0x75, 0x73, 0x68, 0x20,
        ]
    )

    /// The 8 runs, one per restore form × FixRecommendBrowser.
    static let pushRuns: [IMEPushRun] = [
        physicalHPlain, physicalHFix, wholeTailPlain, wholeTailFix,
        wholeWordPlain, wholeWordFix, perCharacterPlain, perCharacterFix,
    ]
}
