import Foundation

/// English texts and output markers of the TERMTAB checks (`TT.*`), as the copy shows them (`Terminal.xcstrings`).
public enum TermTabLabels {
    /// The named action of a terminal tab in the editor area's strip (`EditorTerminalTabButton`), also the editor
    /// strip's button that moves every terminal back to the panel (`TerminalLayoutButton`).
    public static let moveToPanelAction = "Show Terminals in Panel"
    /// The terminal panel header's button that moves every terminal into the editor strip (`TerminalLayoutButton`).
    public static let showAsTabsButton = "Show Terminals as Tabs"
    /// The maximize button's VoiceOver label, in the panel header and in the editor strip (`TerminalMaximizeButton`).
    public static let maximizeButton = "Maximize Terminal"
    /// The prefix of the loop's numbered lines (`TermTabReading.loopCommand`).
    public static let loopPrefix = "TTB-"
    /// The prefix of the line that carries the shell's PID (`TermTabReading.pidCommand`).
    public static let pidPrefix = "TTPID-"
    /// The editor area's empty state title (`editor.empty.title`): shown only while no editor tab is active.
    public static let editorEmptyTitle = "No file open"
    /// The start of the dim line a restored terminal shows under its saved output (`terminal.restore.separator`).
    public static let restoredMarkerPrefix = "Restored "
    /// The in-sync fixture's file, a row of the Files sidebar: shown exactly while the sidebar is (not maximized).
    public static let sidebarFileName = "README.md"
}
