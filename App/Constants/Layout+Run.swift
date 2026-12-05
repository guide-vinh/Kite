import CoreGraphics

/// Sizes of the Run segment (step 47): its rows and headers use the Changes list's (`Layout+GitChanges`), so the three
/// sidebar segments line up.
extension Layout {
    /// Height of a section header (Tasks, a group, Problems): the Changes section header's.
    static let runSectionHeaderHeight: ScalableLength = changeSectionHeaderHeight
    /// Padding before a header's title and after its trailing button.
    static let runHeaderLeadingPadding: ScalableLength = sectionHeaderRowLeadingPadding
    static let runHeaderTrailingPadding: ScalableLength = sectionHeaderRowTrailingPadding
    /// A task row's Run button: the Changes row actions' size.
    static let runRowButtonSize: ScalableLength = changeActionSize
    /// The glyph column before a row's text: the file-type symbol's frame.
    static let runRowGlyphColumn: ScalableLength = mediumIconSize
    /// Point size of a row's glyph: the file-type symbol's.
    static let runRowGlyphPointSize: ScalableLength = fileSymbolPointSize
    /// Space above and below a note row's text (loading, empty, a failure, the shell integration note) when it wraps.
    static let runNoteVerticalPadding: ScalableLength = 4
    /// Space between a note's text and its action (Read Output).
    static let runNoteActionGap: ScalableLength = 4
}
