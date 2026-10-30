import AppKit
@testable import Kite
import Testing

/// Every text / meaningful-glyph pair the app chrome draws reaches its WCAG threshold in every theme, light AND dark.
/// A failure is fixed in the colors (`themes.json` → `make themes`), never by lowering a threshold.
@MainActor
struct UIContrastGuardTests {
    @Test(arguments: ContrastScope.all)
    func everyUIPairMeetsItsThreshold(scope: ContrastScope) throws {
        for pair in UIContrastPairs.all {
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= pair.threshold, "\(pair.name) [\(scope)]: \(ratio) < \(pair.threshold)")
        }
    }

    /// High Contrast's design target: text ≥ 7:1 (stricter than, and in addition to, the 4.5 above).
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func highContrastTextReachesSevenToOne(appearance: NSAppearance.Name) throws {
        let scope = ContrastScope(theme: .highContrast, appearance: appearance)
        let pairs = UIContrastPairs.highContrastTextPairs
        #expect(pairs.count >= 30)
        for pair in pairs {
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= WCAGContrast.highContrastText, "\(pair.name) [\(scope)]: \(ratio)")
        }
    }

    @Test func pairListCoversEveryStatusBadge() {
        let badgeNames = UIContrastPairs.badgePairs.map(\.name)
        #expect(badgeNames.count == GitChangeStatus.allCases.count + 1)
        #expect(badgeNames.contains(UIContrastPairs.selectedRowBadgeName))
    }

    /// The chrome on the terminal surface passes when the terminal theme is the app theme (the shipped default,
    /// "Match app theme"). Cross-theme combinations are measured only (`writeMeasuredTables`).
    @Test(arguments: ContrastScope.all)
    func terminalSurfaceChromePassesWhenTheTerminalMatchesTheApp(scope: ContrastScope) throws {
        for pair in CrossThemeTerminalPairs.all {
            let ratio = try pair.ratio(app: scope, terminal: scope.theme)
            #expect(ratio >= pair.threshold, "\(pair.name) [\(scope)]: \(ratio)")
        }
    }

    @Test func crossThemeMeasurementCoversEveryCombination() throws {
        let count = try CrossThemeTerminalPairs.measureAll().count
        let themes = ThemeID.allCases.count
        #expect(count == themes * themes * 2 * CrossThemeTerminalPairs.all.count)
    }

    /// Opt-in (`KITE_SNAPSHOT_DIR`): writes one measured table per theme, the minima and the cross-theme table.
    @Test func writeMeasuredTables() throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        for theme in ThemeID.allCases {
            try ContrastTables.themeTable(theme)
                .write(
                    to: directory.appending(path: "contrast-\(theme.rawValue).md"),
                    atomically: true,
                    encoding: .utf8
                )
        }
        try ContrastTables.minimaTable()
            .write(to: directory.appending(path: "contrast-minima.md"), atomically: true, encoding: .utf8)
        try ContrastTables.crossTable()
            .write(to: directory.appending(path: "contrast-cross.md"), atomically: true, encoding: .utf8)
    }
}
