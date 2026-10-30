import AppKit
@testable import Kite
import Testing

/// Every text / meaningful-glyph pair the app chrome draws reaches its WCAG threshold in light AND dark.
/// A failure is fixed in the colors (assets / Palette), never by lowering a threshold.
@MainActor
struct UIContrastGuardTests {
    @Test func everyUIPairMeetsItsThresholdInLightAndDark() throws {
        for pair in UIContrastPairs.all {
            for (name, appearance) in AppearanceColorResolver.appearances {
                let ratio = try pair.ratio(in: appearance)
                #expect(
                    ratio >= pair.threshold,
                    "\(pair.name) [\(name)]: \(ratio) < \(pair.threshold)"
                )
            }
        }
    }

    @Test func pairListCoversEveryStatusBadge() {
        let badgeNames = UIContrastPairs.badgePairs.map(\.name)
        #expect(badgeNames.count == GitChangeStatus.allCases.count + 1)
    }

    /// File name of the measured table (the render round's prefix, as `KiteSkySnapshotTests`).
    private static let tableFileName = "h-contrast-table.md"

    /// Opt-in (`KITE_SNAPSHOT_DIR`): writes the measured table for the report.
    @Test func writeMeasuredTable() throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        var lines = ["| Pair | Threshold | Light | Dark |", "|---|---|---|---|"]
        var minima: [Double: (light: Double, dark: Double)] = [:]
        for pair in UIContrastPairs.all + UIContrastPairs.decorationPairs {
            let light = try pair.ratio(in: .aqua)
            let dark = try pair.ratio(in: .darkAqua)
            let ratios = "\(WCAGContrast.format(light)) | \(WCAGContrast.format(dark))"
            lines.append("| \(pair.name) | \(pair.threshold) | \(ratios) |")
            if pair.threshold > 0 {
                let current = minima[pair.threshold] ?? (.infinity, .infinity)
                minima[pair.threshold] = (min(current.light, light), min(current.dark, dark))
            }
        }
        lines += try TerminalContrastPairs.tableLines()
        lines += ["", "| Minimum (asserted pairs) | Threshold | Light | Dark |", "|---|---|---|---|"]
        for (threshold, minimum) in minima.sorted(by: { $0.key > $1.key }) {
            let ratios = "\(WCAGContrast.format(minimum.light)) | \(WCAGContrast.format(minimum.dark))"
            lines.append("| UI pairs | \(threshold) | \(ratios) |")
        }
        lines += TerminalContrastPairs.minimumLines()
        try (lines.joined(separator: "\n") + "\n")
            .write(to: directory.appending(path: Self.tableFileName), atomically: true, encoding: .utf8)
    }
}
