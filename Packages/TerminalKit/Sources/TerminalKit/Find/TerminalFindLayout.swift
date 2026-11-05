import CoreGraphics

/// Sizes, opacities and symbols of the terminal find bar and its highlights (brief T12 B3; CLAUDE.md §4).
enum TerminalFindLayout {
    /// Distance of the bar from the grid view's top and trailing edges.
    static let barMargin: CGFloat = 8
    /// Padding between the bar's edge and its controls.
    static let barHorizontalPadding: CGFloat = 8
    static let barVerticalPadding: CGFloat = 6
    /// Space between the bar's controls.
    static let controlSpacing: CGFloat = 4
    /// Corner radius and border width of the bar.
    static let barCornerRadius: CGFloat = 8
    static let barBorderWidth: CGFloat = 1
    /// Width of the search field.
    static let searchFieldWidth: CGFloat = 200
    /// Smallest width of the match label, so "3 of 120" does not make the bar jump while typing.
    static let matchLabelMinimumWidth: CGFloat = 64
    /// Opacity of the highlight behind every match but the current one (the current one is opaque).
    static let otherMatchOpacity: Double = 0.4
    /// SF Symbols of the bar's buttons.
    static let previousSymbol = "chevron.up"
    static let nextSymbol = "chevron.down"
    static let caseSensitiveSymbol = "textformat"
    static let closeSymbol = "xmark.circle.fill"
}
