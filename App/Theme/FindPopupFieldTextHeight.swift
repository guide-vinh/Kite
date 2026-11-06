import CoreGraphics

/// The height of a Find in Files popup field's text line at each UI text size: what AppKit measures for a single line
/// of the field's font (`FindPopupTextField` gives it explicitly, so SwiftUI's text field layout is not involved).
/// Not a `ScalableLength`: a font's line height does not scale with the factor (13 pt is 16, 15 pt is 19, 17 pt is 20).
struct FindPopupFieldTextHeight: Equatable, Sendable {
    let small: CGFloat
    let medium: CGFloat
    let large: CGFloat
    let extraLarge: CGFloat

    /// The height at `scale`. The text sizes are the only scales there are; another factor scales the Medium height.
    func height(at scale: UIScale) -> CGFloat {
        switch scale.factor {
        case TextScale.smallFactor: small
        case TextScale.mediumFactor: medium
        case TextScale.largeFactor: large
        case TextScale.extraLargeFactor: extraLarge
        default: scale.length(ScalableLength(medium))
        }
    }
}
