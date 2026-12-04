import CoreGraphics

/// Sizes of the Chat composer at the bottom of the Chat view (CHATSEND).
extension Layout {
    /// Padding around the composer, inside the Chat view (left and right as the list's).
    static let chatComposerVerticalPadding: ScalableLength = 8
    /// Padding between the field's border and its text.
    static let chatComposerFieldHorizontalPadding: ScalableLength = 8
    static let chatComposerFieldVerticalPadding: ScalableLength = 6
    /// Corner radius of the field.
    static let chatComposerCornerRadius: CGFloat = 8
    /// Space between the field and its buttons, and between the field and the status line under it.
    static let chatComposerSpacing: ScalableLength = 6
    /// Side of the Send and Stop buttons' symbols.
    static let chatComposerButtonSide: ScalableLength = 22
    /// The field's height before its text view reported its own, as a multiple of the body text size (about a line).
    static let chatComposerFirstLineFactor: CGFloat = 1.25
    /// Side of an image thumbnail above the composer's field (CHATIMAGE), its corner radius and its remove button.
    static let chatComposerThumbnailSide: ScalableLength = 48
    static let chatComposerThumbnailCornerRadius: CGFloat = 6
    static let chatComposerThumbnailRemoveSide: ScalableLength = 16
    /// How far the remove button sits outside the thumbnail's top-right corner.
    static let chatComposerThumbnailRemoveOffset: ScalableLength = 5
}
