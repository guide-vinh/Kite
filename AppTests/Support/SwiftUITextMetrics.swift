import AppKit

/// Measures text in the system font, for SwiftUI texts whose font the accessibility tree does not expose. The font
/// is inferred from the frame's height: a frame `lines` lines tall in a font of line height `h` is `lines × h`
/// tall, within `LayoutAuditLimits.lineHeightTolerance` per line (SwiftUI's line heights differ from
/// `NSLayoutManager.defaultLineHeight` by up to a point). The fonts tried are Kite's text-style fonts first
/// (`LayoutAuditLimits.inferredTextStyles`, each with its own taller line height), then the system font at every size
/// of `LayoutAuditLimits.inferredFontSizes`. Each font and line count that explains the height is tried; the text
/// fits when one of them wraps it at the frame's width into exactly that many lines (RV1-P7: with fewer lines the
/// hypothesis does not explain the frame). Regular weight: a one-line measure is a lower bound (bold is wider), so a
/// one-line regular label is never a false alarm; a wrapped bold label that takes a line fewer in regular has no
/// hypothesis left and is reported.
@MainActor
struct SwiftUITextMetrics {
    /// One explanation of a frame: `lines` lines of `font` (a text style's font, or the system font at a size).
    struct Hypothesis: Equatable {
        let font: NSFont
        /// `font` is one of Kite's text-style fonts (preferred over a system size that explains the frame as well).
        let isTextStyle: Bool
        let lines: Int
        /// How far `lines` lines of the font are from the frame's height (points).
        let mismatch: Double

        var fontSize: Double {
            Double(font.pointSize)
        }

        /// Orders hypotheses of one line count: closest height, then a text style, then the larger font.
        var tieBreak: (Double, Int, Double) {
            (mismatch, isTextStyle ? 0 : 1, -fontSize)
        }
    }

    /// Text that does not fit: what it needs at the hypothesis that comes closest.
    struct Shortfall: Equatable {
        let fontSize: Double
        let neededWidth: Double
        let neededHeight: Double
    }

    /// `(font, line height)` for Kite's text styles, then for every size of `LayoutAuditLimits.inferredFontSizes`.
    private let lineHeights: [(font: NSFont, isTextStyle: Bool, height: Double)]

    init() {
        let layoutManager = NSLayoutManager()
        let styles = LayoutAuditLimits.inferredTextStyles.map { (NSFont.preferredFont(forTextStyle: $0), true) }
        let sizes = LayoutAuditLimits.inferredFontSizes.map { (NSFont.systemFont(ofSize: $0), false) }
        lineHeights = (styles + sizes).map { font, isTextStyle in
            (font, isTextStyle, Double(layoutManager.defaultLineHeight(for: font)))
        }
    }

    /// The hypotheses that explain a frame `height` points tall, fewest lines first.
    func hypotheses(height: Double) -> [Hypothesis] {
        (1 ... LayoutAuditLimits.maximumInferredLines).flatMap { lines in
            lineHeights
                .filter {
                    abs(Double(lines) * $0.height - height) <= LayoutAuditLimits.lineHeightTolerance * Double(lines)
                }
                .map {
                    Hypothesis(
                        font: $0.font, isTextStyle: $0.isTextStyle, lines: lines,
                        mismatch: abs(Double(lines) * $0.height - height)
                    )
                }
        }
    }

    /// The font size `label` is drawn at in `size`: that of the first hypothesis that holds it, else the first one.
    func inferredFontSize(of label: String, in size: CGSize) -> Double? {
        let all = hypotheses(height: size.height)
        return (all.first { fits(label, in: size, as: $0) } ?? all.first)?.fontSize
    }

    /// `nil` when `label` fits `size` under some hypothesis (or when no hypothesis explains the height, so nothing
    /// can be judged); otherwise what it needs under the hypothesis of fewest lines that matches the height best
    /// (a text style, then the larger font, on a tie).
    func shortfall(of label: String, in size: CGSize) -> Shortfall? {
        let all = hypotheses(height: size.height)
        guard let fewest = all.first?.lines, !all.contains(where: { fits(label, in: size, as: $0) }),
              let closest = all.filter({ $0.lines == fewest }).min(by: { $0.tieBreak < $1.tieBreak })
        else {
            return nil
        }
        let width = Self.measure(label, font: closest.font, width: nil).width
        let height = Self.measure(label, font: closest.font, width: size.width).height
        return Shortfall(fontSize: closest.fontSize, neededWidth: width, neededHeight: height)
    }

    /// The hypothesis holds: `label` wrapped at the frame's width (plus `textFitTolerance`) in its font takes exactly
    /// its number of lines (Lead rule, brief RV1-P7). Fewer lines means the frame would not be that tall in that font
    /// (a one-line label is not "two lines of 10 pt", RV1-P6 seed 1b); more means the text is cut.
    private func fits(_ label: String, in size: CGSize, as hypothesis: Hypothesis) -> Bool {
        Self.lineCount(of: label, font: hypothesis.font, width: size.width + LayoutAuditLimits.textFitTolerance)
            == hypothesis.lines
    }

    /// The lines `label` takes in `font` wrapped at `width`: its wrapped height in lines of the font's own height.
    static func lineCount(of label: String, font: NSFont, width: Double) -> Int {
        let lineHeight = measure(label, font: font, width: nil).height
        guard lineHeight > 0 else {
            return 0
        }
        return Int((measure(label, font: font, width: width).height / lineHeight).rounded())
    }

    /// The size `label` takes in `font`: on one line when `width` is `nil`, else wrapped to `width`.
    static func measure(_ label: String, font: NSFont, width: Double?) -> CGSize {
        let bounds = CGSize(width: width ?? .greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        let rect = NSAttributedString(string: label, attributes: [.font: font])
            .boundingRect(with: bounds, options: [.usesLineFragmentOrigin, .usesFontLeading])
        return CGSize(width: rect.width.rounded(.up), height: rect.height.rounded(.up))
    }
}
