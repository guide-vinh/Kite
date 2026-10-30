/// The user's reported case (2026-10-30): typing `git push` with OpenKey Telex shows `git puâh` in Kite.
///
/// Telex turns "pus" into "pú" (s = sắc: Backspace + "ú"); on "h", "push" is not Vietnamese, so OpenKey restores the
/// English word. The restore's exact form is not documented, so every plausible form is modelled.
enum OpenKeyPushSequences {
    static let expectedLine = "git push "

    /// Physical virtual key codes (ANSI layout).
    private static let keyCodes: [Character: UInt16] = [
        "g": 5, "i": 34, "t": 17, " ": 49, "p": 35, "u": 32, "s": 1, "h": 4,
    ]

    static func physical(_ text: String) -> [OpenKeyStep] {
        text.map { .physical(String($0), keyCode: keyCodes[$0] ?? 0) }
    }

    enum Restore: String, CaseIterable, Sendable {
        /// Backspace "ú", send "us", let the physical "h" through.
        case oneBackspaceThenPhysicalH
        /// Backspace "ú", send "ush" in one event.
        case oneBackspaceWholeTail
        /// Backspace "pú", send "push" in one event.
        case twoBackspacesWholeWord
        /// Backspace "ú", send "u", "s", "h" as three synthetic events.
        case oneBackspacePerCharacter
    }

    static func steps(restore: Restore, fixBrowser: Bool) -> [OpenKeyStep] {
        var steps = physical("git pu")
        steps += OpenKeyStep.replacement(deleting: 1, with: "ú", fixBrowser: fixBrowser) // "s" swallowed
        switch restore {
        case .oneBackspaceThenPhysicalH:
            steps += OpenKeyStep.replacement(deleting: 1, with: "us", fixBrowser: fixBrowser)
            steps += physical("h")
        case .oneBackspaceWholeTail:
            steps += OpenKeyStep.replacement(deleting: 1, with: "ush", fixBrowser: fixBrowser)
        case .twoBackspacesWholeWord:
            steps += OpenKeyStep.replacement(deleting: 2, with: "push", fixBrowser: fixBrowser)
        case .oneBackspacePerCharacter:
            steps += OpenKeyStep.replacement(deleting: 1, with: "u", fixBrowser: fixBrowser)
            steps += [.synthetic("s"), .synthetic("h")]
        }
        return steps + physical(" ")
    }
}
