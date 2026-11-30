import Foundation

/// The copy's English texts the terminal, window and project checks (A–R, 42.7, 42.8) rely on, copied from the app's
/// string catalogs and source (each line names its key or source). The run expects the copy's UI in English.
public enum TerminalLabels {
    // MARK: Menus (explore dump of the release copy)

    /// The standard About item of the app menu, `About <CFBundleName>`.
    public static func aboutItem(appName: String) -> String {
        "About \(appName)"
    }

    /// The Settings scene's app menu item (SwiftUI).
    public static let settingsItem = "Settings…"
    public static let fileMenu = "File"
    /// `terminal.menu.newTab` and `terminal.menu.newAISession`, in this order in the File menu.
    public static let newTerminalTabItem = "New Terminal Tab"
    public static let newAISessionItem = "New AI Session"
    /// `menu.view.bigger` / `menu.view.smaller` (View > Bigger / Smaller: the focused pane's code font).
    public static let biggerMenu = ["View", "Bigger"]
    public static let smallerMenu = ["View", "Smaller"]

    // MARK: Settings (`Settings.xcstrings`)

    /// `settings.tab.*`: the Settings tab chips (buttons with these labels).
    public static let generalTab = "General"
    public static let terminalTab = "Terminal"
    /// `settings.tab.shell`: the tab that holds the engine switch since the step 50 split of Settings > Terminal
    /// (`ShellSettingsView` → `TerminalEngineSettingsSection`).
    public static let shellTab = "Shell"
    public static let keymapTab = "Keymap"
    /// `settings.keymap.search`: the Keymap filter field's label.
    public static let keymapSearchField = "Search shortcuts"
    /// `settings.keymap.action.newAISession`: the filter text and its one row.
    public static let keymapFilterText = "New AI Session"
    /// `settings.general.aiSession.field`: the Custom command field's label (shown only while Custom is the
    /// default agent, `AIAgentsSettingsSection`).
    public static let aiSessionField = "Custom command"
    /// `terminal.agent.custom` / `terminal.agent.claudeCode`: options of the "Default agent" picker
    /// (`settings.general.aiSession.defaultAgent`).
    public static let customAgent = "Custom"
    public static let claudeCodeAgent = "Claude Code"
    /// `settings.general.openProjectsIn.currentWindow` / `.newWindow`: the segments of "Open projects in".
    public static let currentWindow = "Current window"
    public static let newWindow = "New window"
    /// `settings.terminal.engine.kite`: the engine switch's label, on the Shell tab (`shellTab`).
    public static let kiteEngineSwitch = "Kite terminal (beta)"

    // MARK: Settings keys (`AppSettings`), read from the copy's own domain

    public static let aiSessionKey = "terminal.aiSessionCommand"
    public static let openTargetKey = "projects.openTarget"
    public static let terminalFontSizeKey = "terminal.fontSize"
    public static let editorFontSizeKey = "editor.fontSize"

    // MARK: Terminal header (`Terminal.xcstrings`)

    /// `terminal.newTab`: the "+" button.
    public static let newTabButton = "New Tab"
    /// `terminal.newAISession`: the sparkle button.
    public static let newAISessionButton = "New AI Session"
    /// `terminal.maximize`: the Maximize Terminal button (same label while maximized).
    public static let maximizeButton = "Maximize Terminal"
    /// `terminal.tab.bell`: part of a pill's combined label while it has a bell mark and does not need the user
    /// (`TerminalPillAgentMarks.attentionLabel`).
    public static let pillBell = "Bell rang"
    /// `terminal.tab.needsYou`: the same mark's label while the tab needs the user (step 50 A3, 68330c30): a bell in
    /// a tab that is not seen raises this (`TerminalTabsViewModel+AgentState.raiseAttention`).
    public static let pillNeedsYou = "Needs you"
    /// `terminal.aiSession.dismiss`: the notice's × button.
    public static let dismiss = "Dismiss"
    /// `terminal.aiSession.notFound`: the notice names the command and says this.
    public static let notFoundPart = "was not found in your login shell"
    /// `terminal.overflow.label` ("2 more tabs" / "1 more tab").
    public static func overflowLabel(hidden: Int) -> String {
        hidden == 1 ? "1 more tab" : "\(hidden) more tabs"
    }

    /// `terminal.bellJump.help`: the maximized header's bell button.
    public static func bellJump(project: String) -> String {
        "Terminal bell in \(project)"
    }

    /// `terminal.terminate.title.project`: the Close Project question.
    public static let thisProject = "this project"
    /// `projectRail.menu.closeProject`: the tile's context menu item.
    public static let closeProjectMenuItem = "Close Project…"
    /// EditorKit `editor.accessibility.textView`: the editor's text area.
    public static let editorTextArea = "Editor"
    /// `panel.openFolder.prompt`: the open panel's default button.
    public static let openPanelPrompt = "Open"
    /// ROWL: the Edit menu item with the open panel's Go to key, ⇧⌘G (`editor.menu.findPrevious`,
    /// `ShortcutRegistry.findPrevious`), named when the Go to field is not found.
    public static let findPreviousPath = ["Edit", "Find Previous"]
    /// The stand-in AI tool's output (`FixtureContents.standInScript`).
    public static let standInOutput = "stand-in running"
    /// The AI command of check D, which exists nowhere.
    public static let missingTool = "kite-no-such-tool"
    /// The typing checks' text (G, H).
    public static let gitPush = "git push"
}
