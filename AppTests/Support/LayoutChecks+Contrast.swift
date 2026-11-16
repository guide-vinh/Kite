import CoreGraphics

extension LayoutChecks {
    /// Enabled static texts whose drawn text contrasts with its background below WCAG AA: 4.5, or 3.0 for large text
    /// (≥ 18 pt, or ≥ 14 pt bold). `sample` reads the colours in a frame (`TextContrastSampler.sample`); a frame it
    /// cannot judge (`nil`: nothing drawn, or one colour) is skipped. Disabled text is exempt, as in WCAG. A SwiftUI
    /// text's size is inferred from its frame (`SwiftUITextMetrics`).
    static func contrast(
        _ elements: [LayoutElement],
        sample: (CGRect) -> TextContrastSample?
    ) -> [LayoutFinding] {
        let metrics = SwiftUITextMetrics()
        return elements.compactMap { element in
            guard element.role == staticText, element.isEnabled, !element.label.isEmpty, !element.frame.isEmpty,
                  let colors = sample(element.frame)
            else {
                return nil
            }
            let size = element.fontSize ?? metrics.inferredFontSize(of: element.label, in: element.frame.size)
            let minimum = isLarge(size: size, weight: element.fontWeight)
                ? LayoutAuditLimits.largeTextContrastMinimum
                : LayoutAuditLimits.contrastMinimum
            guard colors.ratio < minimum else {
                return nil
            }
            return LayoutFinding(
                kind: .contrast, role: element.role, label: element.label, path: element.path,
                measured: colors.ratio, limit: minimum,
                detail: "contrast \(WCAGContrast.format(colors.ratio)), needs \(WCAGContrast.format(minimum)) "
                    + "(text \(colors.text) on \(colors.background))"
            )
        }
    }

    /// WCAG large text: ≥ 18 pt, or ≥ 14 pt bold. Unknown size: not large (the stricter minimum).
    static func isLarge(size: Double?, weight: Double?) -> Bool {
        guard let size else {
            return false
        }
        let bold = (weight ?? 0) >= LayoutAuditLimits.boldWeight
        return size >= LayoutAuditLimits.largeTextSize || (bold && size >= LayoutAuditLimits.largeBoldTextSize)
    }
}
