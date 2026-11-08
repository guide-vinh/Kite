import AppKit
import SwiftUI

/// A UI font described by its Medium size and traits, resolved for the chosen UI text size by `UIScale.font(_:)`
/// (`.uiFont(_:)` in views). Three kinds:
/// - text (`init(size:weight:design:italic:)`): a system font of `size`, scaled by the text rule (0.5 pt steps,
///   10 pt floor);
/// - a text style (`style(_:weight:bold:)`): at Medium exactly the SwiftUI text-style font it replaces (`Font.body`,
///   `Font.headline.weight(.semibold)`, `Font.caption.bold()`), so Medium stays pixel-identical; at other sizes a
///   system font of the style's macOS point size, scaled;
/// - a glyph (`glyph(_:weight:)`): an SF Symbol whose point size is an icon size (`ScalableLength`), scaled by the
///   length rule (whole points, no text floor).
struct FontToken: Equatable, Sendable {
    /// The Medium point size (for a text style: its macOS point size).
    let size: CGFloat
    let weight: Font.Weight?
    let design: Font.Design?
    let isItalic: Bool
    /// The SwiftUI text style this token stands for, if any.
    let textStyle: Font.TextStyle?
    /// A text-style token drawn with `.bold()` (not the same `Font` as `.weight(.bold)`).
    let isBold: Bool
    /// The size is an icon size: scaled as a length.
    let isGlyph: Bool
    /// Text defined as this many points below a `TypeRamp` tier (`size` + offset), so it follows that tier at every
    /// text size rather than scaling on its own (`UIScale.textSize(_:belowTierBy:)`).
    let tierOffset: CGFloat?

    /// A system font of `size` points.
    init(
        size: CGFloat,
        weight: Font.Weight? = nil,
        design: Font.Design? = nil,
        italic: Bool = false,
        tierOffset: CGFloat? = nil
    ) {
        self.init(
            size: size, weight: weight, design: design, isItalic: italic, textStyle: nil, isBold: false, isGlyph: false,
            tierOffset: tierOffset
        )
    }

    private init(
        size: CGFloat,
        weight: Font.Weight?,
        design: Font.Design?,
        isItalic: Bool,
        textStyle: Font.TextStyle?,
        isBold: Bool,
        isGlyph: Bool,
        tierOffset: CGFloat? = nil
    ) {
        self.size = size
        self.weight = weight
        self.design = design
        self.isItalic = isItalic
        self.textStyle = textStyle
        self.isBold = isBold
        self.isGlyph = isGlyph
        self.tierOffset = tierOffset
    }

    /// The SwiftUI text style `style` (with `weight` or `.bold()` applied, as the original font was written).
    static func style(_ style: Font.TextStyle, weight: Font.Weight? = nil, bold: Bool = false) -> FontToken {
        FontToken(
            size: style.macPointSize, weight: weight, design: nil, isItalic: false,
            textStyle: style, isBold: bold, isGlyph: false
        )
    }

    /// An SF Symbol at the icon size `size`.
    static func glyph(_ size: ScalableLength, weight: Font.Weight? = nil) -> FontToken {
        FontToken(
            size: size.base, weight: weight, design: nil, isItalic: false, textStyle: nil, isBold: false, isGlyph: true
        )
    }

    /// The same token, monospaced.
    func monospaced() -> FontToken {
        FontToken(
            size: size, weight: weight, design: .monospaced, isItalic: isItalic,
            textStyle: textStyle, isBold: isBold, isGlyph: isGlyph, tierOffset: tierOffset
        )
    }
}

private extension Font.TextStyle {
    /// The style's point size on macOS (`NSFont.preferredFont(forTextStyle:)`; e.g. body 13, callout 12).
    var macPointSize: CGFloat {
        NSFont.preferredFont(forTextStyle: appKitStyle).pointSize
    }

    var appKitStyle: NSFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .body: .body
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        @unknown default: .body // A style added later: sized as body text.
        }
    }
}
