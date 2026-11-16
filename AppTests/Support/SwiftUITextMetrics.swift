import AppKit

/// Measures text in the system font, for SwiftUI texts whose font the accessibility tree does not expose. The font
/// size is inferred from the frame's height: a frame `lines` lines tall in a font of line height `h` is `lines × h`
/// tall, within `LayoutAuditLimits.lineHeightTolerance` per line (SwiftUI's line heights differ from
/// `NSLayoutManager.defaultLineHeight` by up to a point). Each size and line count that explains the height is
/// tried; the text fits when one of them holds all of it. Regular weight, so a measure is a lower bound (bold is
/// wider): the check can miss a tight label, but does not raise a false alarm for a regular one.
@MainActor
struct SwiftUITextMetrics {
    /// One explanation of a frame: `lines` lines of the system font at `fontSize`.
    struct Hypothesis: Equatable {
        let fontSize: Double
        let lines: Int
        /// How far `lines` lines of the font are from the frame's height (points).
        let mismatch: Double
    }

    /// Text that does not fit: what it needs at the hypothesis that comes closest.
    struct Shortfall: Equatable {
        let fontSize: Double
        let neededWidth: Double
        let neededHeight: Double
    }

    /// `(font size, line height)` for every size of `LayoutAuditLimits.inferredFontSizes`.
    private let lineHeights: [(size: Double, height: Double)]

    init() {
        let layoutManager = NSLayoutManager()
        lineHeights = LayoutAuditLimits.inferredFontSizes.map { size in
            (size, Double(layoutManager.defaultLineHeight(for: NSFont.systemFont(ofSize: size))))
        }
    }

    /// The hypotheses that explain a frame `height` points tall, fewest lines first.
    func hypotheses(height: Double) -> [Hypothesis] {
        (1 ... LayoutAuditLimits.maximumInferredLines).flatMap { lines in
            lineHeights
                .filter {
                    abs(Double(lines) * $0.height - height) <= LayoutAuditLimits.lineHeightTolerance * Double(lines)
                }
                .map { Hypothesis(fontSize: $0.size, lines: lines, mismatch: abs(Double(lines) * $0.height - height)) }
        }
    }

    /// The font size `label` is drawn at in `size`: that of the first hypothesis that holds it, else the first one.
    func inferredFontSize(of label: String, in size: CGSize) -> Double? {
        let all = hypotheses(height: size.height)
        return (all.first { fits(label, in: size, as: $0) } ?? all.first)?.fontSize
    }

    /// `nil` when `label` fits `size` under some hypothesis (or when no hypothesis explains the height, so nothing
    /// can be judged); otherwise what it needs under the hypothesis of fewest lines that matches the height best
    /// (the larger font on a tie).
    func shortfall(of label: String, in size: CGSize) -> Shortfall? {
        let all = hypotheses(height: size.height)
        guard let fewest = all.first?.lines, !all.contains(where: { fits(label, in: size, as: $0) }),
              let closest = all.filter({ $0.lines == fewest }).min(by: {
                  ($0.mismatch, -$0.fontSize) < ($1.mismatch, -$1.fontSize)
              })
        else {
            return nil
        }
        let font = NSFont.systemFont(ofSize: closest.fontSize)
        let width = Self.measure(label, font: font, width: nil).width
        let height = Self.measure(label, font: font, width: size.width).height
        return Shortfall(fontSize: closest.fontSize, neededWidth: width, neededHeight: height)
    }

    private func fits(_ label: String, in size: CGSize, as hypothesis: Hypothesis) -> Bool {
        let font = NSFont.systemFont(ofSize: hypothesis.fontSize)
        let tolerance = LayoutAuditLimits.textFitTolerance
        if hypothesis.lines == 1 {
            return Self.measure(label, font: font, width: nil).width <= size.width + tolerance
        }
        return Self.measure(label, font: font, width: size.width + tolerance).height <= size.height + tolerance
    }

    /// The size `label` takes in `font`: on one line when `width` is `nil`, else wrapped to `width`.
    static func measure(_ label: String, font: NSFont, width: Double?) -> CGSize {
        let bounds = CGSize(width: width ?? .greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        let rect = NSAttributedString(string: label, attributes: [.font: font])
            .boundingRect(with: bounds, options: [.usesLineFragmentOrigin, .usesFontLeading])
        return CGSize(width: rect.width.rounded(.up), height: rect.height.rounded(.up))
    }
}
