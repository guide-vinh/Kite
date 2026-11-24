import AppKit
@testable import Kite
import SwiftUI
import Testing

/// G3-B phase 1, the Supervisor's fit test for form A (the sessions board as a fourth sidebar segment): at Extra Large
/// text in the narrowest sidebar (`Layout.sidebarMinimumWidth(at:)`), the four navigator chips and the board rows'
/// texts must show no truncation. Measures each piece's needed (natural) width and the width the layout gives it
/// (fitted), writes the table to the test log, and expects fitted ≥ needed for every piece.
///
/// - Chips: the regular row (every chip labelled) must fit; `ViewThatFits` otherwise falls back to the compact row,
///   where only the selected chip keeps its label (the others' labels are hidden, which counts as not fitting here).
/// - Rows (`SessionsBoardFixture`): line 1 name (fitted = width − chip − time − gaps), line 2 context text (width − bar
///   − gap), line 3 project and branch (width − Review − gap), inside the row's content width (sidebar − both
///   content insets − mark column − mark gap).
@MainActor
struct SessionsBoardFitTests {
    @MainActor
    private struct Measure {
        let scale: UIScale
        let locale: Locale

        func natural(_ view: some View) -> CGFloat {
            let themed = view
                .environment(\.uiScale, scale)
                .environment(\.palette, Palette(theme: .kiteSky))
                .environment(\.locale, locale)
                .fixedSize()
            return NSHostingView(rootView: themed).fittingSize.width
        }

        func text(_ string: String, _ font: FontToken) -> CGFloat {
            natural(Text(verbatim: string).uiFont(font).lineLimit(1))
        }
    }

    private struct Line: CustomStringConvertible {
        let name: String
        let needed: CGFloat
        let fitted: CGFloat

        var fits: Bool {
            fitted + LayoutAuditLimits.textFitTolerance >= needed
        }

        var description: String {
            String(format: "%@: needed %.1f, fitted %.1f%@", name, needed, fitted, fits ? "" : "  <- TRUNCATED")
        }
    }

    private static let size = UITextSize.extraLarge

    @Test(arguments: ["en", "vi"])
    func fourChipsFitTheNarrowestSidebar(language: String) {
        let lines = chipLines(language: language)
        let report = lines.map(\.description).joined(separator: "\n")
        print("G3-B fit, chips, \(Self.size) \(language):\n\(report)")
        let fits = lines.allSatisfy(\.fits)
        withKnownIssue(
            "G3-B phase 1: the fit test's result decides the form (see the hand-back)",
            isIntermittent: true
        ) {
            #expect(fits, "\(report)")
        }
    }

    @Test(arguments: ["en", "vi"])
    func rowTextsFitTheNarrowestSidebar(language: String) {
        let lines = rowLines(language: language)
        let report = lines.map(\.description).joined(separator: "\n")
        print("G3-B fit, rows, \(Self.size) \(language):\n\(report)")
        let fits = lines.allSatisfy(\.fits)
        withKnownIssue(
            "G3-B phase 1: the fit test's result decides the form (see the hand-back)",
            isIntermittent: true
        ) {
            #expect(fits, "\(report)")
        }
    }

    private func chipLines(language: String) -> [Line] {
        let scale = Self.size.scale
        let measure = Measure(scale: scale, locale: Locale(identifier: language))
        let width = CGFloat(Layout.sidebarMinimumWidth(at: scale))
        let spacing = scale.length(Layout.navigatorChipSpacing)
        let inset = scale.length(Layout.sidebarNavigatorInset)
        let chips = SidebarNavigatorItem.allCases.map { item in
            let selected = item == .sessions
            let chip = measure.natural(
                SidebarNavigatorChipLabel(item: item, isSelected: selected, badge: item == .changes ? "42" : nil)
                    .modifier(ChipButtonWrap(isSelected: selected))
            )
            return (item, chip)
        }
        let needed = inset + chips.map(\.1).reduce(0, +) + spacing * CGFloat(chips.count - 1)
        let fitsRow = needed <= width
        var lines = chips.map { item, chip in
            // In the compact row a chip that is not selected loses its label: its fitted width is its glyph's.
            Line(name: "chip \(item)", needed: chip, fitted: fitsRow ? chip : 0)
        }
        lines.append(Line(
            name: "regular row (4 chips, badge 42) in sidebar \(Int(width))",
            needed: needed,
            fitted: width
        ))
        return lines
    }

    private func rowLines(language: String) -> [Line] {
        let scale = Self.size.scale
        let locale = Locale(identifier: language)
        let bundle = LocalizedBundle.bundle(for: locale)
        let measure = Measure(scale: scale, locale: locale)
        let board = SessionsBoardFixture().board
        let sidebar = CGFloat(Layout.sidebarMinimumWidth(at: scale))
        let content = sidebar - 2 * scale.length(Layout.popupRowContentInset) - scale
            .length(Layout.menuBarMarkColumnWidth)
            - scale.length(Layout.menuBarMarkGap)
        let gap = scale.length(Layout.menuBarRowItemGap)
        let review = measure.natural(
            Button(SessionsBoardText.review(bundle: bundle, locale: locale)) {}
                .buttonStyle(SessionsBoardReviewButtonStyle())
        )
        return board.rows.flatMap { row -> [Line] in
            let chip = measure.natural(MenuBarStateChip(state: row.state))
            let time = row.since.map { measure.text(
                MenuBarRowText.time($0.duration(to: board.now), bundle: bundle, locale: locale),
                Typography.menuBarRowDetail
            ) } ?? 0
            let name = measure.text(row.name, Typography.menuBarRowTitle)
            let bar = row.context?.fraction == nil ? 0 : scale.length(Layout.menuBarContextBarWidth) + gap
            let second = measure.text(
                MenuBarRowText.secondLine(of: row, bundle: bundle, locale: locale), Typography.menuBarRowDetail
            )
            let separator = MenuBarRowText.headerSeparator(bundle: bundle, locale: locale)
            let place = measure.text(row.projectName, Typography.menuBarRowDetail)
                + (row.branch.map { measure.text(separator + $0, Typography.menuBarRowDetail) } ?? 0)
            return [
                Line(name: "\(row.name) / name", needed: name, fitted: min(name, content - chip - time - 2 * gap)),
                Line(name: "\(row.name) / context", needed: second, fitted: min(second, content - bar)),
                Line(name: "\(row.name) / project·branch", needed: place, fitted: min(place, content - review - gap)),
            ]
        }
    }
}

/// The navigator chip's button style around a measured chip label (`SidebarNavigatorRow`'s).
private struct ChipButtonWrap: ViewModifier {
    let isSelected: Bool

    func body(content: Content) -> some View {
        Button {} label: {
            content
        }
        .buttonStyle(SidebarNavigatorChipStyle(isSelected: isSelected))
    }
}
