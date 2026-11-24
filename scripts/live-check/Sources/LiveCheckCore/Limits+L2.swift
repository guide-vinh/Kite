import Foundation

/// Counts of the LC2 terminal, single-file-open and Run checks (`L2.*`), app values copied with their source named.
public extension Limits {
    /// `TerminalKitLimits.scrollbackPageOverlapLines`: a scrollback page is one screen less this many lines.
    static let l2PageOverlapLines = 1
    /// `L2.term.keys`: numbered lines printed (far more than a screen, far fewer than the scrollback keeps).
    static let l2ScrollLines = 400
    /// `L2.term.keys`: lines of the pager file `less` shows from its end.
    static let l2PagerLines = 300
    /// `L2.term.pill`: lines of the first burst (more than a screen) and of the second.
    static let l2PillFirstBurst = 200
    static let l2PillSecondBurst = 40
    /// `L2.term.pill`: lines printed while the view is at the bottom (no pill may show).
    static let l2BottomBurst = 50
    /// `L2.term.pill`: how far (pt) the pill's centre may sit from the terminal's horizontal centre (the pill keeps the
    /// overlay scroller's width clear on both sides, so it is centred in the view).
    static let l2CentreTolerance: CGFloat = 2
    /// The Run segment's menu item toggles shown → focused → hidden: at most this many presses to show it.
    static let l2ToolWindowPresses = 3
}
