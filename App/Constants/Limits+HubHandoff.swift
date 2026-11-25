/// Limits of Send to Coordinator… (G9).
extension Limits {
    /// Names tried in the hub's handoff folder for one second and project (`-2`, `-3` … after the first) before the
    /// handoff gives up with an error; an existing file is never overwritten.
    static let hubHandoffNameAttempts = 50
    /// The longest project slug in a handoff file's name, in characters.
    static let hubHandoffSlugLength = 40
    /// Changed files the handoff file lists; more are summed up as "… and K more".
    static let hubHandoffListedFiles = 200
    /// The note field's lines before it scrolls.
    static let hubHandoffNoteLines = 4
}
