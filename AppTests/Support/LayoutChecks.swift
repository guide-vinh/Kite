import AppKit

/// The layout audit's checks: pure functions over a window's elements (`LayoutElementCollector`), so each can be
/// tested on synthetic elements. Every threshold is in `LayoutAuditLimits`.
@MainActor
enum LayoutChecks {
    static let staticText = NSAccessibility.Role.staticText.rawValue

    /// Roles a person clicks or types into.
    static let interactiveRoles: Set<String> = Set([
        NSAccessibility.Role.button, .checkBox, .radioButton, .popUpButton, .menuButton, .textField, .slider,
        .link, .comboBox,
    ].map(\.rawValue))

    static func isInteractive(_ element: LayoutElement) -> Bool {
        interactiveRoles.contains(element.role)
    }

    // MARK: Truncated

    /// Text that needs more room than its frame: AppKit by its cell's own fitting size; SwiftUI static text by its
    /// label measured in the system font at the size its frame's height implies (`SwiftUITextMetrics`).
    static func truncations(_ elements: [LayoutElement]) -> [LayoutFinding] {
        let metrics = SwiftUITextMetrics()
        return elements.compactMap { truncation(of: $0, metrics: metrics) }
    }

    private static func truncation(of element: LayoutElement, metrics: SwiftUITextMetrics) -> LayoutFinding? {
        guard !element.label.isEmpty, !element.frame.isEmpty else {
            return nil
        }
        let tolerance = LayoutAuditLimits.textFitTolerance
        if let fitting = element.fittingSize {
            if fitting.width > element.frame.width + tolerance {
                return finding(.truncated, element, measured: fitting.width, limit: element.frame.width, unit: "wide")
            }
            if fitting.height > element.frame.height + tolerance {
                return finding(.truncated, element, measured: fitting.height, limit: element.frame.height, unit: "tall")
            }
            return nil
        }
        guard element.role == staticText else {
            return nil
        }
        if let fontSize = element.fontSize {
            return knownFontTruncation(of: element, fontSize: fontSize)
        }
        guard let shortfall = metrics.shortfall(of: element.label, in: element.frame.size) else {
            return nil
        }
        return finding(.truncated, element, measured: shortfall.neededWidth, limit: element.frame.width, unit: "wide")
    }

    /// Static text whose font is known but whose cell size is not: measured on one line, or wrapped when the frame
    /// is taller than one line.
    private static func knownFontTruncation(of element: LayoutElement, fontSize: Double) -> LayoutFinding? {
        let weight = NSFont.Weight(rawValue: element.fontWeight ?? NSFont.Weight.regular.rawValue)
        let font = NSFont.systemFont(ofSize: fontSize, weight: weight)
        let single = SwiftUITextMetrics.measure(element.label, font: font, width: nil)
        let tolerance = LayoutAuditLimits.textFitTolerance
        if single.height + tolerance >= element.frame.height {
            return single.width > element.frame.width + tolerance
                ? finding(.truncated, element, measured: single.width, limit: element.frame.width, unit: "wide")
                : nil
        }
        let wrapped = SwiftUITextMetrics.measure(element.label, font: font, width: element.frame.width + tolerance)
        return wrapped.height > element.frame.height + tolerance
            ? finding(.truncated, element, measured: wrapped.height, limit: element.frame.height, unit: "tall")
            : nil
    }

    private static func finding(
        _ kind: LayoutFinding.Kind,
        _ element: LayoutElement,
        measured: Double,
        limit: Double,
        unit: String
    ) -> LayoutFinding {
        LayoutFinding(
            kind: kind, role: element.role, label: element.label, path: element.path, measured: measured,
            limit: limit, detail: "needs \(format(measured)) pt \(unit), has \(format(limit)) pt"
        )
    }

    /// A number of points with at most one decimal.
    static func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}
