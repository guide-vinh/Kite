/// The hunk header layouts the HUNKS design renders compare (design phase only: nothing in the app uses them yet).
enum HunkDesignOption: String, CaseIterable, Sendable {
    /// Labelled chips at the header's trailing end, on every hunk, always shown.
    case trailingChips = "a-trailing-chips"
    /// Icon buttons at the trailing end, only on the hunk under the pointer or with keyboard focus.
    case focusIcons = "b-focus-icons"
    /// Text links right after the `@@` header text, on every hunk.
    case inlineLinks = "c-inline-links"
}
