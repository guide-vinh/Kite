import CoreGraphics

/// What fits the Find in Files popup's filter line (ADR 0036): the filter glyph, the disclosure, the two glob fields,
/// and the status text on the right. A pure computation over the card width and the measured text widths, so the
/// decision is the same at every layout pass.
struct FindPopupFilterRow: Equatable {
    let cardWidth: CGFloat
    let scale: UIScale
    /// The disclosure's label, measured (0 when there is none).
    let labelWidth: CGFloat
    /// The status text on the right, measured (0 when there is none).
    let statusWidth: CGFloat

    /// How many `spacingMedium` gaps the row has: glyph, disclosure, field, field, spacer's minimum, status.
    private static let gapCount: CGFloat = 6
    private static let fieldCount: CGFloat = 2

    /// Whether both glob fields still get `Layout.findPopupGlobMinWidth` with the disclosure's label in the row.
    var fieldsKeepTheirWidth: Bool {
        fieldWidth(withLabel: true) >= scale.length(Layout.findPopupGlobMinWidth)
    }

    /// The width each glob field gets, with or without the disclosure's label.
    func fieldWidth(withLabel: Bool) -> CGFloat {
        let chevron = scale.length(Layout.treeDisclosureWidth)
        let label = withLabel ? labelWidth + scale.length(Layout.spacingXSmall) : 0
        let fixed = 2 * scale.length(Layout.spacingXLarge) + scale.length(Layout.findPopupFilterGlyphWidth) + chevron
            + label + statusWidth + Self.gapCount * scale.length(Layout.spacingMedium)
        return (cardWidth - fixed) / Self.fieldCount
    }
}
