import Foundation

/// The copy's English AX labels and menu titles the checks look for (from the app's String Catalogs; the copy runs
/// with `-AppleLanguages (en)`). If the app renames one, the check reports "blocked: <label> not found" and the AX
/// dump in the evidence folder shows what is there instead.
public enum UILabels {
    // Terminal strip (Terminal.xcstrings)
    public static let newTab = "New Tab"
    public static let newAISession = "New AI Session"
    public static let closeTab = "Close Tab"
    /// Status icons inside a pill: not pills.
    public static let pillStatusLabels: Set<String> = ["Claude running", "Running", "Bell", "Exited"]
    // Editor (Editor.xcstrings)
    public static let editorInfo = "Get Info"
    // Git (Git.xcstrings, Workspace.xcstrings)
    public static let stage = "Stage"
    public static let stagedSection = "Staged"
    public static let changesSection = "Changes"
    public static let branchPopup = "Switch to or create a branch…"
    public static let stageFailurePrefix = "Kite couldn’t stage"
    public static let commitRejected = "The commit was rejected"
    // Cards (Search.xcstrings, Terminal.xcstrings)
    public static let quickOpen = "Open Quickly"
    public static let commandHistory = "Command History"
    public static let searching = "Searching…"
    /// `terminal.aiSession.notFound`: "“%@” was not found in your login shell. …"
    public static let aiToolNotFoundFragment = "was not found in your login shell"

    /// Menu paths (menu bar title, then items).
    public enum Menu {
        public static let newTerminalTab = ["File", "New Terminal Tab"]
        public static let newAISession = ["File", "New AI Session"]
        public static let commandHistory = ["File", "Command History…"]
        public static let closeTab = ["File", "Close Tab"]
        public static let openQuickly = ["File", "Open Quickly…"]
        public static let findInFiles = ["Edit", "Find in Files…"]
        public static let filesToolWindow = ["View", "Tool Windows", "Files"]
        public static let changesToolWindow = ["View", "Tool Windows", "Changes"]
        public static let terminalToolWindow = ["View", "Tool Windows", "Terminal"]
        public static let branches = ["Git", "Branches…"]
        public static let commit = ["Git", "Commit…"]
    }
}
