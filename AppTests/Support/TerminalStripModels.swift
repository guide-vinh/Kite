import CoreGraphics
@testable import Kite
import SwiftUI

/// The strip model a hosted `TerminalTabBarView` lays out (step 50 W5): its pills fit their titles, so a test that
/// checks the drawn strip against the model builds the model from the same natural widths (`TerminalPillMeasure`,
/// each tab's own title and mark) rather than from equal pills.
@MainActor
enum TerminalStripModels {
    /// The natural width of each of `tabs`' pills at `scale` (no agent detected: the fakes run a plain shell).
    static func naturalWidths(of tabs: [TerminalTab], scale: UIScale) -> [CGFloat] {
        let typography = SidebarTypography.tokens(for: AppSettings.sidebarTextSize.defaultValue, scale: scale)
        let measure = TerminalPillMeasure(scale: scale, titlePointSize: typography.pillTitlePointSize)
        return tabs.map { tab in
            measure.naturalWidth(
                of: tab, mark: TerminalPillMark.resolve(
                    hasExited: tab.hasExited,
                    isRunning: tab.isRunning,
                    isClaude: false
                )
            )
        }
    }

    /// The natural widths of pills titled `titles` (display titles) with the running dot and no bell mark, at `scale`.
    static func naturalWidths(titles: [String], scale: UIScale) -> [CGFloat] {
        let typography = SidebarTypography.tokens(for: AppSettings.sidebarTextSize.defaultValue, scale: scale)
        let measure = TerminalPillMeasure(scale: scale, titlePointSize: typography.pillTitlePointSize)
        return titles.map { measure.naturalWidth(title: $0, mark: .running, showsAttentionMark: false) }
    }

    /// The model of a header `width` wide (the window's, already at `scale`) showing `tabs`, not maximized.
    static func strip(width: CGFloat, tabs: [TerminalTab], scale: UIScale) -> TerminalTabStripOverflow {
        strip(
            available: width - 2 * scale.length(Layout.terminalHeaderLeadingInset),
            naturalWidths: naturalWidths(of: tabs, scale: scale),
            scale: scale
        )
    }

    /// The model for pills of `naturalWidths` in `available` (the header minus its insets), not maximized.
    nonisolated static func strip(
        available: CGFloat, naturalWidths: [CGFloat], scale: UIScale
    ) -> TerminalTabStripOverflow {
        TerminalTabStripOverflow(
            available: available,
            naturalWidths: naturalWidths,
            floor: scale.length(Layout.terminalTabInlineMinWidth),
            minimumTabWidth: scale.length(Layout.terminalTabMinWidth),
            maximumTabWidth: scale.length(Layout.terminalTabMaxWidth),
            buttonsWidth: scale.length(Layout.terminalHeaderButtonsWidth),
            compactButtonsWidth: scale.length(Layout.terminalHeaderCompactButtonsWidth),
            overflowButtonWidth: scale.length(Layout.terminalHeaderOverflowButtonWidth),
            spacing: scale.length(Layout.terminalPillSpacing)
        )
    }
}
