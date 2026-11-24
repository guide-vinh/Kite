import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The navigator's three chips (Run since step 47) and the count badge stay whole inside the sidebar at every UI text
/// size, at that size's
/// default and minimum sidebar width, in English and Vietnamese, with a one-, two- and three-digit badge (brief 30 G2).
/// The row is the regular one wherever it fits (so Medium keeps its chips), and tightens only when it would be cut.
@MainActor
struct SidebarNavigatorFitTests {
    private static let counts = [7, 42, 999]

    private func row(selection: SidebarTab, count: Int, isCompact: Bool, scale: UIScale, locale: String) -> some View {
        SidebarNavigatorRow(
            selection: .constant(selection), badge: CountFormatting.text(count, locale: Locale(identifier: locale)),
            isCompact: isCompact, accessibilityTitle: { _ in "" }
        )
        .environment(\.uiScale, scale)
        .environment(\.palette, Palette(theme: .kiteSky))
        .environment(\.locale, Locale(identifier: locale))
    }

    /// The natural width of the row: its leading inset plus the chips (the Spacer hugs).
    private func natural(_ view: some View) -> CGFloat {
        NSHostingView(rootView: view.fixedSize()).fittingSize.width
    }

    @Test(arguments: UITextSize.allCases, ["en", "vi"])
    func chipsFitTheSidebar(size: UITextSize, locale: String) {
        let scale = size.scale
        for selection in SidebarTab.allCases {
            for count in Self.counts {
                let regular = natural(row(
                    selection: selection,
                    count: count,
                    isCompact: false,
                    scale: scale,
                    locale: locale
                ))
                let compact = natural(row(
                    selection: selection,
                    count: count,
                    isCompact: true,
                    scale: scale,
                    locale: locale
                ))
                for width in [Layout.sidebarDefaultWidth(at: scale), Layout.sidebarMinimumWidth(at: scale)] {
                    // Whatever `ViewThatFits` picks, a row is whole: the regular one when it fits, else the compact.
                    let fits = regular <= width || compact <= width
                    #expect(fits, "\(size) \(locale) \(selection) badge \(count) in \(width): \(regular) / \(compact)")
                }
            }
        }
    }

    /// Medium keeps the regular row at the widest sidebar, otherwise the compact row; every chip stays whole
    /// (PO-approved
    /// 2026-11-20, S47: three labelled chips need about 273 pt, more than the 260 pt default and the 220 pt minimum).
    @Test(arguments: ["en", "vi"])
    func mediumKeepsTheRegularRow(locale: String) {
        let scale = UIScale.medium
        for count in [7, 42] {
            let regular = natural(row(
                selection: .changes, count: count, isCompact: false, scale: scale, locale: locale
            ))
            let compact = natural(row(
                selection: .changes, count: count, isCompact: true, scale: scale, locale: locale
            ))
            #expect(regular <= Layout.sidebarMaxWidth, "\(locale) badge \(count) at the widest sidebar: \(regular)")
            for width in [Layout.sidebarDefaultWidth(at: scale), Layout.sidebarMinimumWidth(at: scale)] {
                #expect(regular <= width || compact <= width, "\(locale) badge \(count) in \(width): \(compact)")
            }
        }
    }
}
