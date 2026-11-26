import Foundation

/// Durations of the LC2 terminal, single-file-open and Run checks (`L2.*`); no L2 file waits with a literal.
public extension Timing {
    /// The numbered output a check prints shows in the Kite terminal's view.
    static let l2OutputWait: Duration = .seconds(15)
    /// `L2.term.pill`: the shell's pause between the first and the second burst of output, long enough for the check
    /// to scroll up first (typed as the `sleep` argument).
    static let l2PillPauseArgument = "8"
    /// `L2.term.pill`: the pill shows once the second burst arrives (pause plus margin).
    static let l2PillWait: Duration = .seconds(15)
    /// A scrollback move (key or menu item) shows in the view.
    static let l2ScrollWait: Duration = .seconds(3)
    /// `L2.term.pill`: quiet time at the bottom after output, before "no pill" is judged.
    static let l2NoPillSettle: Duration = .seconds(1)
    /// A full-screen program (`less`) took the alternate screen / gave it back.
    static let l2AlternateScreenWait: Duration = .seconds(5)
    /// A file handed to the copy (by path or the panel) shows in an editor tab and the window title.
    static let l2FileOpenWait: Duration = .seconds(10)
    /// The open panel appears, or goes away after Cancel / Open.
    static let l2PanelWait: Duration = .seconds(8)
    /// "Nothing opened": how long a Cancel or an unresolved problem click is watched for a change.
    static let l2NothingOpensSettle: Duration = .seconds(2)
    /// Task detection lists the Run sample's task after the segment is shown.
    static let l2TaskListWait: Duration = .seconds(10)
    /// `make check` ends and the Problems summary shows the run's state.
    static let l2RunEndWait: Duration = .seconds(30)
}
