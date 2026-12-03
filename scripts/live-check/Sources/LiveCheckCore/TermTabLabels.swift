import Foundation

/// English texts and output markers of the TERMTAB checks (`TT.*`), as the copy shows them (`Terminal.xcstrings`).
public enum TermTabLabels {
    /// The named action of a terminal tab in the editor area's strip (`EditorTerminalTabButton`).
    public static let moveToPanelAction = "Move to Terminal Panel"
    /// The prefix of the loop's numbered lines (`TermTabReading.loopCommand`).
    public static let loopPrefix = "TTB-"
    /// The prefix of the line that carries the shell's PID (`TermTabReading.pidCommand`).
    public static let pidPrefix = "TTPID-"
}
