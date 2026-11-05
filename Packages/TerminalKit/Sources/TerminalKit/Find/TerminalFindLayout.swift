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
    /// Corner radius and inner edge width of the bar: the Floating Glass level-3 card (radius 12, 1 pt edge; round 3).
    static let barCornerRadius: CGFloat = 12
    static let barBorderWidth: CGFloat = 1
    /// The card's contact shadow (spec §4 level 3: y 1, blur 3 → layer radius 1.5) and ambient shadow (y 18, blur 48
    /// → layer radius 24). A design blur is twice the layer's shadow radius.
    static let contactShadowOffsetY: CGFloat = 1
    static let contactShadowRadius: CGFloat = 1.5
    static let ambientShadowOffsetY: CGFloat = 18
    static let ambientShadowRadius: CGFloat = 24
    /// The shadow layers' opacity: full, so a shadow's strength is its colour's alpha (the app's shadow tokens).
    static let shadowOpacity: Float = 1
    /// How far past the card a shadow's mask reaches, in shadow radii (a blur fades out within about three).
    static let shadowMaskReach: CGFloat = 3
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
