/// How OpenKey restores "pú" to "push" (transcribed from step 10's `OpenKeyPushSequences.Restore`).
public enum IMERestoreForm: String, CaseIterable, Sendable {
    /// Backspace "ú", send "us", let the physical "h" through.
    case oneBackspaceThenPhysicalH
    /// Backspace "ú", send "ush" in one event.
    case oneBackspaceWholeTail
    /// Backspace "pú", send "push" in one event.
    case twoBackspacesWholeWord
    /// Backspace "ú", send "u", "s", "h" as three synthetic events.
    case oneBackspacePerCharacter
}
