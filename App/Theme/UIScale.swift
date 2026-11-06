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
    /// above `base` because of that floor).
    func textSize(_ base: CGFloat) -> CGFloat {
        guard !isIdentity else {
            return base
        }
        let floor = min(base, TextScale.minimumTextSize)
        return max(floor, Self.rounded(base * factor, step: TextScale.fontStep))
    }

    /// A length: scaled and rounded to `TextScale.lengthStep` (ties up).
    func length(_ token: ScalableLength) -> CGFloat {
        guard !isIdentity else {
            return token.base
        }
        return Self.rounded(token.base * factor, step: TextScale.lengthStep)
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
        let size = token.isGlyph ? length(ScalableLength(token.size)) : textSize(token.size)
        return Font.system(size: size, weight: token.isBold ? .bold : token.weight, design: token.design)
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
