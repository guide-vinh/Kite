import AppKit
@testable import Kite

/// The measured contrast tables the opt-in `UIContrastGuardTests.writeMeasuredTables` writes for the report: one table
/// per theme, the minima per theme × appearance, and the cross-theme terminal surface.
@MainActor
enum ContrastTables {
    typealias Terminal = TerminalContrastPairs

    /// Every UI and terminal pair of `theme`, light and dark columns.
    static func themeTable(_ theme: ThemeID) throws -> String {
        let light = ContrastScope(theme: theme, appearance: .aqua)
        let dark = ContrastScope(theme: theme, appearance: .darkAqua)
        var lines = ["# \(theme.rawValue)", "", "| Pair | Threshold | Light | Dark |", "|---|---|---|---|"]
        for pair in UIContrastPairs.all + UIContrastPairs.decorationPairs {
            let ratios = try "\(WCAGContrast.format(pair.ratio(in: light))) | \(WCAGContrast.format(pair.ratio(in: dark)))"
            lines.append("| \(pair.name) | \(pair.threshold) | \(ratios) |")
        }
        lines += Terminal.tableLines(for: theme)
        return lines.joined(separator: "\n") + "\n"
    }

    /// The minimum of each group per theme × appearance (the `themes.json` `lightMin` / `darkMin` groups).
    static func minimaTable() throws -> String {
        var lines = [
            "| Theme | Mode | text (4.5) | non-text (3) | selection (1.6) | terminal fg (7) | terminal group | "
                + "ANSI (7) | dim default fg | lowest dim ANSI |",
            "|---|---|---|---|---|---|---|---|---|---|",
        ]
        for scope in ContrastScope.all {
            let terminal = Terminal.theme(scope.theme, scope.appearance)
            let values = try [
                minimum(threshold: WCAGContrast.text, scope),
                minimum(threshold: WCAGContrast.nonText, scope),
                minimum(threshold: WCAGContrast.unfocusedSelection, scope),
                Terminal.ratio(terminal.foreground, on: terminal),
                Terminal.terminalGroupMinimum(terminal),
                Terminal.lowestANSI(terminal),
                Terminal.dimRatio(terminal.foreground, on: terminal),
                Terminal.lowestDimANSI(terminal),
            ].map(WCAGContrast.format)
            let row = [scope.theme.rawValue, scope.appearanceName] + values
            lines.append("| " + row.joined(separator: " | ") + " |")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The lowest asserted UI pair with `threshold` in `scope`.
    static func minimum(threshold: Double, _ scope: ContrastScope) throws -> Double {
        try UIContrastPairs.all.filter { $0.threshold == threshold }.map { try $0.ratio(in: scope) }.min() ?? 0
    }

    /// Every cross-theme terminal surface measurement, then the minimum and the failing combinations.
    static func crossTable() throws -> String {
        let measurements = try CrossThemeTerminalPairs.measureAll()
        var lines = ["| App theme | Mode | Terminal theme | Pair | Threshold | Ratio |", "|---|---|---|---|---|---|"]
        for item in measurements {
            lines.append(
                "| \(item.app.theme.rawValue) | \(item.app.appearanceName) | \(item.terminal.rawValue) | \(item.pair) | "
                    + "\(item.threshold) | \(WCAGContrast.format(item.ratio))\(item.passes ? "" : " FAIL") |"
            )
        }
        let textMinimum = measurements.filter { $0.threshold == WCAGContrast.text }.map(\.ratio).min() ?? 0
        let failures = measurements.filter { !$0.passes }
        lines += ["", "Minimum text pair: \(WCAGContrast.format(textMinimum)). Failing: \(failures.count)."]
        return lines.joined(separator: "\n") + "\n"
    }
}
