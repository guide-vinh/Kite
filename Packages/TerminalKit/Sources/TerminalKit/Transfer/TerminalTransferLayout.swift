import CoreGraphics

/// Sizes and opacities of the drop highlight and the image paste hint (step 50 W2, A8; CLAUDE.md §4).
enum TerminalTransferLayout {
    /// The drop highlight: an accent-coloured edge over a faint accent wash, in the content padding around the view
    /// (step 50 X4b). `highlightOutset` is how far it reaches past the view's frame: the edge then lies 1 pt clear of
    /// the first column and of the failed-command bars (`TerminalFailureMarkLayout`: from 4 pt left of the first
    /// column), inside the App's 12 pt vertical and 16 pt horizontal padding.
    static let highlightBorderWidth: CGFloat = 2
    static let highlightOutset: CGFloat = 3
    static let highlightCornerRadius: CGFloat = 4
    static let highlightFillOpacity: CGFloat = 0.08
    /// The hint card: its distance from the view's bottom edge and sides, its padding and corner radius (a small
    /// Floating Glass card, as the find bar's), and its 1 pt inner edge.
    static let hintMargin: CGFloat = 12
    static let hintHorizontalPadding: CGFloat = 12
    static let hintVerticalPadding: CGFloat = 7
    static let hintCornerRadius: CGFloat = 10
    static let hintBorderWidth: CGFloat = 1
    /// The widest the hint card grows; a narrower view wraps it inside its own width less the margins.
    static let hintMaximumWidth: CGFloat = 420
}
