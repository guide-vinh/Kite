import Foundation

/// The colours found in the rect of one text element of a captured bitmap (`TextContrastSampler`).
struct TextContrastSample: Equatable, Sendable {
    /// The dominant colour of the rect.
    let background: RGBA
    /// The colour, covering at least `LayoutAuditLimits.contrastMinimumTextShare` of the rect, with the largest
    /// contrast to `background`.
    let text: RGBA
    /// The share of the rect's pixels `text` covers (0...1).
    let textShare: Double

    /// WCAG contrast of `text` on `background`.
    var ratio: Double {
        WCAGContrast.ratio(text, background)
    }
}
