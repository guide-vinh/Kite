/// Step 10's OpenKey/Telex runs as literal expected PTY bytes (TE-IN-02), for round B to replay through the real
/// `NSTextInputClient` view, and for `KeyEncoder` to replay today.
///
/// `entries` are the 48 runs of step 10's `OpenKeyPushReproductionTests`: 4 restore forms × FixRecommendBrowser
/// off/on × keyboard mode {legacy, kitty flags 1, kitty flags 5} × event builder {appKit, coreGraphics}. Bytes are the
/// same in every mode and builder (plain text is UTF-8 in kitty flags 1 and 5), but every entry is listed so round B
/// can iterate them one-to-one. The kitty-mode entries are expectations for round B: `KeyEncoder` has no kitty
/// keyboard mode yet (T14), so its replay covers the bytes only.
///
/// `briefSequences` are the mode-independent rows of step 10's "Brief sequences" table, each with the input kind
/// round B must drive.
public enum IMESequenceFixture {
    public static let entries: [IMEFixtureEntry] = [
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.plain.legacy.appKit", .legacy, .appKit, physicalHPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.plain.legacy.coreGraphics", .legacy, .coreGraphics, physicalHPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.plain.kitty1.appKit", .kitty1, .appKit, physicalHPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.plain.kitty1.coreGraphics", .kitty1, .coreGraphics, physicalHPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.plain.kitty5.appKit", .kitty5, .appKit, physicalHPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.plain.kitty5.coreGraphics", .kitty5, .coreGraphics, physicalHPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.fixBrowser.legacy.appKit", .legacy, .appKit, physicalHFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.fixBrowser.legacy.coreGraphics", .legacy, .coreGraphics, physicalHFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.fixBrowser.kitty1.appKit", .kitty1, .appKit, physicalHFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.fixBrowser.kitty1.coreGraphics", .kitty1, .coreGraphics, physicalHFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.fixBrowser.kitty5.appKit", .kitty5, .appKit, physicalHFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceThenPhysicalH.fixBrowser.kitty5.coreGraphics", .kitty5, .coreGraphics, physicalHFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.plain.legacy.appKit", .legacy, .appKit, wholeTailPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.plain.legacy.coreGraphics", .legacy, .coreGraphics, wholeTailPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.plain.kitty1.appKit", .kitty1, .appKit, wholeTailPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.plain.kitty1.coreGraphics", .kitty1, .coreGraphics, wholeTailPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.plain.kitty5.appKit", .kitty5, .appKit, wholeTailPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.plain.kitty5.coreGraphics", .kitty5, .coreGraphics, wholeTailPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.fixBrowser.legacy.appKit", .legacy, .appKit, wholeTailFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.fixBrowser.legacy.coreGraphics", .legacy, .coreGraphics, wholeTailFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.fixBrowser.kitty1.appKit", .kitty1, .appKit, wholeTailFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.fixBrowser.kitty1.coreGraphics", .kitty1, .coreGraphics, wholeTailFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.fixBrowser.kitty5.appKit", .kitty5, .appKit, wholeTailFix
        ),
        IMEFixtureEntry(
            "push.oneBackspaceWholeTail.fixBrowser.kitty5.coreGraphics", .kitty5, .coreGraphics, wholeTailFix
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.plain.legacy.appKit", .legacy, .appKit, wholeWordPlain
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.plain.legacy.coreGraphics", .legacy, .coreGraphics, wholeWordPlain
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.plain.kitty1.appKit", .kitty1, .appKit, wholeWordPlain
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.plain.kitty1.coreGraphics", .kitty1, .coreGraphics, wholeWordPlain
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.plain.kitty5.appKit", .kitty5, .appKit, wholeWordPlain
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.plain.kitty5.coreGraphics", .kitty5, .coreGraphics, wholeWordPlain
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.fixBrowser.legacy.appKit", .legacy, .appKit, wholeWordFix
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.fixBrowser.legacy.coreGraphics", .legacy, .coreGraphics, wholeWordFix
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.fixBrowser.kitty1.appKit", .kitty1, .appKit, wholeWordFix
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.fixBrowser.kitty1.coreGraphics", .kitty1, .coreGraphics, wholeWordFix
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.fixBrowser.kitty5.appKit", .kitty5, .appKit, wholeWordFix
        ),
        IMEFixtureEntry(
            "push.twoBackspacesWholeWord.fixBrowser.kitty5.coreGraphics", .kitty5, .coreGraphics, wholeWordFix
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.plain.legacy.appKit", .legacy, .appKit, perCharacterPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.plain.legacy.coreGraphics", .legacy, .coreGraphics, perCharacterPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.plain.kitty1.appKit", .kitty1, .appKit, perCharacterPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.plain.kitty1.coreGraphics", .kitty1, .coreGraphics, perCharacterPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.plain.kitty5.appKit", .kitty5, .appKit, perCharacterPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.plain.kitty5.coreGraphics", .kitty5, .coreGraphics, perCharacterPlain
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.fixBrowser.legacy.appKit", .legacy, .appKit, perCharacterFix
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.fixBrowser.legacy.coreGraphics", .legacy, .coreGraphics, perCharacterFix
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.fixBrowser.kitty1.appKit", .kitty1, .appKit, perCharacterFix
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.fixBrowser.kitty1.coreGraphics", .kitty1, .coreGraphics, perCharacterFix
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.fixBrowser.kitty5.appKit", .kitty5, .appKit, perCharacterFix
        ),
        IMEFixtureEntry(
            "push.oneBackspacePerCharacter.fixBrowser.kitty5.coreGraphics", .kitty5, .coreGraphics, perCharacterFix
        ),
    ]
}
