import CoreGraphics

/// A layout length that follows the UI text size (Settings > Appearance > Text size): a row height, a padding, a gap,
/// an icon size. `base` is the Medium value (the literal in `Layout`); views resolve it with `UIScale.length(_:)`
/// (`@Environment(\.uiScale)`). Lengths that must not scale (hairlines, radii, shadows, user-resized widths) stay
/// `CGFloat`.
struct ScalableLength: Equatable, Sendable, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
    /// The Medium value, in points.
    let base: CGFloat

    init(_ base: CGFloat) {
        self.base = base
    }

    init(floatLiteral value: Double) {
        base = CGFloat(value)
    }

    init(integerLiteral value: Int) {
        base = CGFloat(value)
    }

    /// A length made of two others (e.g. an inset plus a padding), scaled as one.
    static func + (lhs: ScalableLength, rhs: ScalableLength) -> ScalableLength {
        ScalableLength(lhs.base + rhs.base)
    }
}
