import Foundation

/// The copy's English texts and settings keys the step 43 checks rely on, copied from the app's string catalogs and
/// source (each line names its key). The Vietnamese texts of 43.9 are in `T43RailTexts`.
public enum T43Labels {
    // MARK: Rename Tab (`Terminal.xcstrings`, FR-TERM-17)

    /// `terminal.tab.rename`: the pill's named action and its context menu item.
    public static let renameTab = "Rename Tab…"
    /// `terminal.menu.renameTab`: File > Rename Terminal Tab….
    public static let renameMenu = ["File", "Rename Terminal Tab…"]
    /// `terminal.tab.renameField`: the inline field's label.
    public static let renameField = "Tab name"
    /// `terminal.restart`: the exit bar's Restart button.
    public static let restart = "Restart"
    /// The name 43.4 and 43.5 give a tab, and the OSC title 43.4 sends.
    public static let customName = "server"
    public static let oscTitle = "other"
    public static let contextMenuName = "ctx"
    public static let cancelledName = "zzz"

    // MARK: Restore terminal tabs (`Settings.xcstrings`, `AppSettings`)

    /// `settings.general.restoresTerminalTabs`: the switch on Settings > General.
    public static let restoreTabsSwitch = "Restore terminal tabs"
    /// `AppSettings.terminalOpenTabs`: the per-project record of open terminal tabs.
    public static let openTabsKey = "terminal.openTabs"

    // MARK: Sidebar (`Workspace.xcstrings`)

    /// `sidebar.tab.label`: the sidebar's navigator group, present while the sidebar shows.
    public static let sidebar = "Sidebar"
    /// `menu.view.toolWindows` > `toolWindow.files`: shows / focuses / hides the sidebar's Files segment.
    public static let filesToolWindowMenu = ["View", "Tool Windows", "Files"]

    // MARK: Watcher banner (`Workspace.xcstrings`, `WatchFailure`)

    /// `workspace.watchFailed` with the folder's display path.
    public static func watchFailed(path: String) -> String {
        "Changes in “\(path)” can’t be watched."
    }

    /// The end of `workspace.watchFailed`, to find the banner's text.
    public static let watchFailedEnd = "can’t be watched."
    /// `workspace.watchFailed.retry`.
    public static let retry = "Retry"
    /// The project folder 43.7 makes unwatchable (the step names a folder called Kite) and the file made meanwhile.
    public static let watchProject = "Kite"
    public static let createdMeanwhile = "created-meanwhile.txt"

    // MARK: Overflow buttons (`Terminal.xcstrings`, `TerminalTabOverflowLabel`)

    /// `terminal.overflow.label.leading`: the button that lists pills hidden on the left ("«N").
    public static func overflowLeading(_ count: Int) -> String {
        count == 1 ? "1 more tab on the left" : "\(count) more tabs on the left"
    }

    /// `terminal.overflow.label.trailingSide`: the second half of the both-sides label.
    public static func overflowTrailingSide(_ count: Int) -> String {
        count == 1 ? "1 more tab on the right" : "\(count) more tabs on the right"
    }

    /// One button for both sides ("»N" with the total): the two halves joined by English `ListFormatter`.
    public static func overflowBoth(leading: Int, trailing: Int) -> String {
        "\(overflowLeading(leading)) and \(overflowTrailingSide(trailing))"
    }

    /// The names 43.6 gives its tabs, so the overflow menus can be compared item by item.
    public static func stripTabName(_ index: Int) -> String {
        "t\(index + 1)"
    }

    // MARK: Fixture folders the step 43 checks make (under the fixtures, removed afterwards)

    /// The parent of the folders 43.3 and 43.5 `cd` into.
    public static let foldersRoot = "t43-folders"
    /// 43.3: "a tab running zsh in folder Packages".
    public static let packagesFolder = "Packages"
    /// 43.5: one folder per restored tab.
    public static let restoreFolders = ["alpha", "beta", "gamma"]
    /// 43.7: the parent of the unwatchable project.
    public static let watchRoot = "t43-watch"
}
