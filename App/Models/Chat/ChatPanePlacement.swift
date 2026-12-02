import CoreGraphics

/// Where one tab's terminal and Chat go in its area (CHATVIEW, design §9). Pure, so the layout rules are tested
/// without views.
///
/// - Closed: the terminal alone, full width.
/// - Beside the terminal (B): the Chat pane takes the trailing `Layout.chatPaneWidthFraction`, never less than the
///   minimum, and the terminal gets the rest, so Claude Code's prompt stays whole beside it (unlike the image viewer,
///   which covers the terminal). When either side would be under the minimum, the pane covers the whole area over the
///   terminal at full width (the image viewer's narrow-window rule). Maximized, the pane covers the whole area and the
///   terminal keeps its beside width under it, so maximizing never resizes the running program.
/// - In place of the terminal (A): Chat covers the whole area; the terminal keeps its full width under it.
struct ChatPanePlacement: Equatable {
    /// The terminal's width (it is never resized by maximizing or by switching A's control).
    let terminalWidth: CGFloat
    /// The Chat's width (0 while closed), drawn at the trailing edge over or beside the terminal.
    let chatWidth: CGFloat
    /// Chat hides the terminal (A, maximized B, or B too narrow for both).
    let coversTerminal: Bool
    /// The pane's header shows (B only; A's control is on the tab bar).
    let showsPaneHeader: Bool

    init(layout: ChatLayout, isOpen: Bool, isMaximized: Bool, width: CGFloat, minimumWidth: CGFloat) {
        let width = max(width, 0)
        guard isOpen else {
            self.init(terminalWidth: width, chatWidth: 0, coversTerminal: false, showsPaneHeader: false)
            return
        }
        switch layout {
        case .inPlaceOfTerminal:
            self.init(terminalWidth: width, chatWidth: width, coversTerminal: true, showsPaneHeader: false)
        case .besideTerminal:
            guard width >= minimumWidth * 2 else {
                self.init(terminalWidth: width, chatWidth: width, coversTerminal: true, showsPaneHeader: true)
                return
            }
            let pane = max(minimumWidth, (width * Layout.chatPaneWidthFraction).rounded())
            self.init(
                terminalWidth: width - pane, chatWidth: isMaximized ? width : pane, coversTerminal: isMaximized,
                showsPaneHeader: true
            )
        }
    }

    private init(terminalWidth: CGFloat, chatWidth: CGFloat, coversTerminal: Bool, showsPaneHeader: Bool) {
        self.terminalWidth = terminalWidth
        self.chatWidth = chatWidth
        self.coversTerminal = coversTerminal
        self.showsPaneHeader = showsPaneHeader
    }
}
