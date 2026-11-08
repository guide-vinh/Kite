import SwiftUI

/// The UI text size as a scale factor (Settings > Appearance > Text size; ADR 0036), and the only code that multiplies
/// by it. Window roots put it in the environment (`\.uiScale`, `AppThemeModifier`); views resolve their `FontToken`s
/// and `ScalableLength`s through it. At Medium (`factor == 1`) every function returns its base value unchanged.
struct UIScale: Equatable, Sendable {
    let factor: CGFloat

    /// Today's look.
    static let medium = UIScale(factor: TextScale.mediumFactor)

    private var isIdentity: Bool {
        factor == TextScale.mediumFactor
    }

    /// A text point size: scaled, rounded to `TextScale.fontStep` (ties up), and not below `minimumTextSize` (nor
    /// above `base` because of that floor). The `TypeRamp` tiers stay distinct: walking the ramp upward, a tier that
    /// lands on or below the tier under it goes one `fontStep` above it, and a size between two tiers is never under
    /// the lower tier (so the result never decreases as `base` rises).
    func textSize(_ base: CGFloat) -> CGFloat {
        guard !isIdentity else {
            return base
        }
        let plain = plainTextSize(base)
        var lowerTier: CGFloat?
        for tier in TypeRamp.tiers where tier <= base {
            let scaled = plainTextSize(tier)
            lowerTier = lowerTier.map { scaled > $0 ? scaled : $0 + TextScale.fontStep } ?? scaled
        }
        return max(plain, lowerTier ?? plain)
    }

    /// A text size defined as `offset` below the tier at `base + offset` (a key cap's text under its hint): the
    /// tier's resolved size minus `offset`, under the same floor as `textSize(_:)`.
    func textSize(_ base: CGFloat, belowTierBy offset: CGFloat) -> CGFloat {
        guard !isIdentity else {
            return base
        }
        return max(Self.textFloor(for: base), textSize(base + offset) - offset)
    }

    /// `textSize(_:)` without the tier rule: scaled, rounded and floored.
    private func plainTextSize(_ base: CGFloat) -> CGFloat {
        max(Self.textFloor(for: base), Self.rounded(base * factor, step: TextScale.fontStep))
    }

    /// The smallest a scaled `base` may be: the floor, but never above `base` itself.
    private static func textFloor(for base: CGFloat) -> CGFloat {
        min(base, TextScale.minimumTextSize)
    }

    /// A length: scaled and rounded to `TextScale.lengthStep` (ties up).
    func length(_ token: ScalableLength) -> CGFloat {
        guard !isIdentity else {
            return token.base
        }
        return Self.rounded(token.base * factor, step: TextScale.lengthStep)
    }

    /// A length that follows the text size upward only: at a factor below 1 it stays at `token.base`.
    func lengthUpward(_ token: ScalableLength) -> CGFloat {
        max(token.base, length(token))
    }

    /// Edge insets of scaled lengths.
    func insets(
        top: ScalableLength = 0, leading: ScalableLength = 0, bottom: ScalableLength = 0, trailing: ScalableLength = 0
    ) -> EdgeInsets {
        EdgeInsets(top: length(top), leading: length(leading), bottom: length(bottom), trailing: length(trailing))
    }

    /// The font of `token` at this scale (see `FontToken`).
    func font(_ token: FontToken) -> Font {
        var font = baseFont(token)
        if token.isItalic {
            font = font.italic()
        }
        return font
    }

    private func baseFont(_ token: FontToken) -> Font {
        if isIdentity, let style = token.textStyle {
            var font = Font(style: style)
            if let weight = token.weight {
                font = font.weight(weight)
            }
            return token.isBold ? font.bold() : font
        }
        return Font.system(size: resolvedSize(token), weight: token.isBold ? .bold : token.weight, design: token.design)
    }

    /// The point size of `token` at this scale (glyphs by the length rule, text by the text rules).
    func resolvedSize(_ token: FontToken) -> CGFloat {
        if token.isGlyph {
            return length(ScalableLength(token.size))
        }
        if let offset = token.tierOffset {
            return textSize(token.size, belowTierBy: offset)
        }
        return textSize(token.size)
    }

    /// `value` rounded to the nearest multiple of `step`, halves away from zero (up, for the positive sizes here).
    private static func rounded(_ value: CGFloat, step: CGFloat) -> CGFloat {
        (value / step).rounded(.toNearestOrAwayFromZero) * step
    }
}

private extension Font {
    /// The SwiftUI text-style font itself (`Font.body`, …), as the original code wrote it.
    init(style: Font.TextStyle) {
        switch style {
        case .largeTitle: self = .largeTitle
        case .title: self = .title
        case .title2: self = .title2
        case .title3: self = .title3
        case .headline: self = .headline
        case .subheadline: self = .subheadline
        case .body: self = .body
        case .callout: self = .callout
        case .footnote: self = .footnote
        case .caption: self = .caption
        case .caption2: self = .caption2
        @unknown default: self = .body // A style added later: drawn as body text.
        }
    }
}
