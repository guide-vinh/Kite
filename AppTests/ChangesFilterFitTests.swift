import AppKit
@testable import Kite
import SwiftUI
import Testing

/// G5-C's control choice for a linked worktree's three views ("All changes", "This session", "Against main"): three
/// chips (`ChangesFilterBar`) do not fit the narrowest sidebar at Extra Large without a cut, so a worktree gets the
/// compact pull-down (`ChangesFilterMenu`), whose visible title, the longest choice, fits whole at every UI text size
/// in the default and the minimum sidebar width, in English and Vietnamese. The two chips of a project that is not a
/// worktree still fit (the measure the pull-down replaces).
@MainActor
struct ChangesFilterFitTests {
    private static let three: [ChangesFilter] = [.all, .session, .base]

    private func natural(_ view: some View, scale: UIScale, locale: String) -> CGFloat {
        let hosted = view
            .fixedSize()
            .environment(\.uiScale, scale)
            .environment(\.palette, Palette(theme: .kiteSky))
            .environment(\.locale, Locale(identifier: locale))
        return NSHostingView(rootView: hosted).fittingSize.width
    }

    private func chips(_ choices: [ChangesFilter], scale: UIScale, locale: String) -> CGFloat {
        natural(
            ChangesFilterBar(choices: choices, selected: .base, baseBranch: "main") { _ in },
            scale: scale, locale: locale
        )
    }

    @Test(arguments: ["en", "vi"])
    func threeChipsAreCutAtExtraLargeInTheNarrowestSidebar(locale: String) {
        let scale = UITextSize.extraLarge.scale
        let width = chips(Self.three, scale: scale, locale: locale)
        #expect(width > Layout.sidebarMinimumWidth(at: scale), "\(locale): \(width)")
    }

    @Test(arguments: UITextSize.allCases, ["en", "vi"])
    func thePullDownFitsEverySidebar(size: UITextSize, locale: String) {
        let scale = size.scale
        for selected in Self.three {
            let width = natural(
                ChangesFilterMenu(choices: Self.three, selected: selected, baseBranch: "main") { _ in },
                scale: scale, locale: locale
            )
            for sidebar in [Layout.sidebarDefaultWidth(at: scale), Layout.sidebarMinimumWidth(at: scale)] {
                #expect(width <= sidebar, "\(size) \(locale) \(selected) in \(sidebar): \(width)")
            }
        }
    }

    @Test(arguments: UITextSize.allCases, ["en", "vi"])
    func twoChipsStillFitWithoutAWorktree(size: UITextSize, locale: String) {
        let scale = size.scale
        let width = chips([.all, .session], scale: scale, locale: locale)
        #expect(width <= Layout.sidebarMinimumWidth(at: scale), "\(size) \(locale): \(width)")
    }
}
