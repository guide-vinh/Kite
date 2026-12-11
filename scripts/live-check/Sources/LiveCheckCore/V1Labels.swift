import Foundation

/// The copy's English Accessibility texts and menu paths the V1 checks rely on, copied from the app's string catalogs
/// and source (each line names its key). The copy runs in the user's language: the run expects English UI texts.
public enum V1Labels {
    /// `ProjectRail.xcstrings` `projectRail.label`: the rail group's label.
    public static let rail = "Projects"
    /// `projectRail.footer.expand` / `projectRail.footer.collapse`: the rail footer's toggle, left out while a
    /// maximized terminal keeps the rail collapsed (`ProjectRailFooterView`).
    public static let expandRail = "Expand Rail"
    public static let collapseRail = "Collapse Rail"
    /// `projectRail.accessibility.current`: first part of the current tile's value.
    public static let currentProject = "current project"
    /// `projectRail.accessibility.bell`: part of a tile's value while its bell mark shows and no tab needs the user.
    public static let bellRang = "terminal bell rang"
    /// `projectRail.accessibility.needsYou`: the same part while a tab of the project needs the user (step 50 A3,
    /// `ProjectRailAccessibility.value`): what a bell in a project not shown raises.
    public static let needsYou = "a terminal needs you"
    /// `projectRail.accessibility.claude`: part of a tile's value while Claude runs in its terminal.
    public static let claudeRunning = "Claude running"
    /// `projectRail.action.closeProject`: the tile's named Accessibility action.
    public static let closeProjectAction = "Close Project"
    /// TerminalKit `terminal.accessibility.label`: the Kite terminal's text area.
    public static let terminal = "Terminal"
    /// `Terminal.xcstrings` `terminal.terminate.confirm`: the Terminate / Cancel question's button.
    public static let terminate = "Terminate"
    /// `Terminal.xcstrings` `terminal.menu.closeTab`: the named action of every terminal pill.
    public static let closeTabAction = "Close Tab"
    /// `Editor.xcstrings` `editor.tabs.label`: the editor's tab bar group.
    public static let editorTabs = "Editor tabs"
    /// The same key in Vietnamese: the strip of a copy run with the Vietnamese UI (crossmode h8).
    public static let editorTabsVietnamese = "Các tab trình soạn thảo"
    /// The strip's label in either UI language.
    public static let editorTabsAnyLanguage: Set<String> = [editorTabs, editorTabsVietnamese]
    /// `projectSwitcher.accessibility.field`: the switcher's field.
    public static let switcherField = "Switch Project"
    /// The Welcome window's identifier (`explore` dump).
    public static let welcomeIdentifier = "welcome"
    /// The persisted project windows (`AppSettings.projectWindows`), the launch restore's input.
    public static let projectWindowsKey = "projects.windows"

    public static let newTerminalTabMenu = ["File", "New Terminal Tab"]
    public static let switchProjectMenu = ["Window", "Switch Project…"]
}
