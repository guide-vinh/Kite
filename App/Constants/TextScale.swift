import CoreGraphics

/// The UI text size factors and rounding rules (Settings > Appearance > Text size; ADR 0036). The only place these
/// numbers appear: `UIScale` applies them, `UITextSize` picks a factor.
enum TextScale {
    /// Small: 90 % of the Medium sizes.
    static let smallFactor: CGFloat = 0.9
    /// Medium: today's look; every token resolves to its base value unchanged.
    static let mediumFactor: CGFloat = 1
    /// Large: 115 %.
    static let largeFactor: CGFloat = 1.15
    /// Extra Large: 130 %.
    static let extraLargeFactor: CGFloat = 1.3
    /// A scaled text size is rounded to the nearest multiple of this (ties round up).
    static let fontStep: CGFloat = 0.5
    /// A scaled length (row height, padding, gap, icon size) is rounded to the nearest multiple of this (ties up).
    static let lengthStep: CGFloat = 1
    /// No scaled text is smaller than this (a base that is already smaller is never enlarged by it).
    static let minimumTextSize: CGFloat = 10
}
