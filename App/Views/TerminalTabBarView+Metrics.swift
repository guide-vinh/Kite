import SwiftUI

/// The terminal header's measures (`TerminalTabBarView`): the strip's overflow model, the pills' natural widths, and
/// the room the buttons and the Chat control keep.
extension TerminalTabBarView {
    /// The strip's geometry for pills of `naturalWidths` in `available` (the header minus its insets).
    func stripModel(available: CGFloat, naturalWidths: [CGFloat]) -> TerminalTabStripOverflow {
        TerminalTabStripOverflow(
            available: available,
            naturalWidths: naturalWidths,
            floor: scale.length(Layout.terminalTabInlineMinWidth),
            minimumTabWidth: scale.length(Layout.terminalTabMinWidth),
            maximumTabWidth: scale.length(Layout.terminalTabMaxWidth),
            buttonsWidth: buttonsWidth(compact: false),
            compactButtonsWidth: buttonsWidth(compact: true),
            overflowButtonWidth: scale.length(Layout.terminalHeaderOverflowButtonWidth),
            spacing: scale.length(Layout.terminalPillSpacing)
        )
    }

    /// Each tab's pill at its natural width (title, marks, close button), measured in this pass.
    func naturalWidths() -> [UUID: CGFloat] {
        let measure = TerminalPillMeasure(scale: scale, titlePointSize: typography.pillTitlePointSize)
        return Dictionary(uniqueKeysWithValues: viewModel.panelTabs.map { tab in
            let mark = TerminalPillMark.resolve(
                hasExited: tab.hasExited, isRunning: tab.isRunning, agent: viewModel.agentKind(ofTab: tab.id)
            )
            return (tab.id, measure.naturalWidth(
                of: tab, mark: mark, showsSecureInput: viewModel.showsSecureInput(tabID: tab.id)
            ))
        })
    }

    /// Each tab's state mark (the throttle applies a mark change at once, `TerminalPillWidthThrottle`).
    func pillMarks() -> [UUID: TerminalPillMark] {
        Dictionary(uniqueKeysWithValues: viewModel.panelTabs.map { tab in
            (tab.id, TerminalPillMark.resolve(
                hasExited: tab.hasExited, isRunning: tab.isRunning, agent: viewModel.agentKind(ofTab: tab.id)
            ))
        })
    }

    /// Changes the laid-out pill widths without animation (a width change never slides the strip).
    func updatePillWidths(_ change: (inout TerminalPillWidthThrottle<UUID>) -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            change(&pillWidths)
        }
    }

    /// The room the Chat control keeps at the trailing end (B's button or A's segments, with the gap before it).
    var chatControlRoom: CGFloat {
        guard let chat else {
            return 0
        }
        let room = chat.layout == .besideTerminal ? Layout.chatToggleButtonRoom : Layout.chatSegmentedControlRoom
        return scale.length(room)
    }

    /// The room the buttons after the pills take: with the agent chevron (inline pills) or without it (`compact`,
    /// scrolling pills), and the maximized header's bell button when it shows.
    func buttonsWidth(compact: Bool) -> CGFloat {
        let bell = maximize?.bellJump == nil ? 0 : scale.length(Layout.terminalHeaderBellButtonWidth)
        let layout = maximize?.showAsTabs == nil ? 0 : scale.length(Layout.terminalHeaderLayoutButtonWidth)
        let hide = maximize?.hide == nil ? 0 : scale.length(Layout.terminalHeaderHideButtonWidth)
        let buttons = compact ? Layout.terminalHeaderCompactButtonsWidth : Layout.terminalHeaderButtonsWidth
        return scale.length(buttons) + bell + layout + hide
    }
}
