import Foundation

/// Named sizes of the editor view (CLAUDE.md §4).
enum EditorLayout {
    /// The hairline between a split diff's columns (points).
    static let diffColumnSeparatorWidth: CGFloat = 1
    /// The fade at a diff column's trailing edge over a row cut there (points).
    static let diffCutRowFadeWidth: CGFloat = 24
    /// What a find match's plate leaves free above and below it, so matches on adjacent rows stay apart (points).
    static let diffMatchVerticalInset: CGFloat = 1
    /// Space between the text and the scroll view edges (points).
    static let textContainerInset = NSSize(width: 4, height: 4)
    /// The gutter always reserves room for at least this many digits.
    static let gutterMinimumDigits = 3
    /// Space left and right of the line numbers (points).
    static let gutterHorizontalPadding: CGFloat = 8
    /// Line numbers are drawn at this fraction of the editor font size.
    static let gutterFontScale: CGFloat = 0.9
    /// Base used when counting the digits of a line number.
    static let decimalBase = 10
    /// Corner radius of the box around a matched bracket pair (points).
    static let bracketBoxCornerRadius: CGFloat = 2
    /// Line width of the box around a matched bracket pair (points).
    static let bracketBoxLineWidth: CGFloat = 1
    /// Opacity of the Show Whitespace marks, applied to the palette's line-number color so they stay faint.
    static let whitespaceMarkOpacity: CGFloat = 0.55
    /// Width of an extra caret's bar with several carets (points), as wide as AppKit's own insertion indicator (whose
    /// ends are rounded the same way).
    static let extraCaretWidth: CGFloat = 2
    /// What an extra caret's bar leaves free at the top and bottom of its line, so carets on adjacent lines do not
    /// join into one line, as AppKit's own indicator (points).
    static let extraCaretVerticalInset: CGFloat = 1
    /// What a fold's placeholder box leaves free on its left and right within its room on the line (points).
    static let foldPlaceholderHorizontalInset: CGFloat = 1
    /// What a fold's placeholder box leaves free at the top and bottom of its line (points).
    static let foldPlaceholderVerticalInset: CGFloat = 2
    /// Corner radius of a fold's placeholder box (points).
    static let foldPlaceholderCornerRadius: CGFloat = 3
    /// Room a fold's placeholder takes on its line besides its "⋯" (points, both sides together).
    static let foldPlaceholderPadding: CGFloat = 8
    /// Opacity of a fold's placeholder box, applied to the palette's line-number color so it stays faint.
    static let foldPlaceholderFillOpacity: CGFloat = 0.18
    /// Width of the gutter's fold marker column, as a fraction of the line-number font size.
    static let foldMarkerColumnScale: CGFloat = 1.1
    /// Size of a fold marker's chevron, as a fraction of the marker column's width.
    static let foldChevronScale: CGFloat = 0.5
    /// Line width of a fold marker's chevron (points).
    static let foldChevronLineWidth: CGFloat = 1.25
}
