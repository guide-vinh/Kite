import CoreKit
import Foundation

extension AppSettings {
    /// The projects (canonical folder URLs, as `Project.url`) whose terminals are shown as editor tabs
    /// (`TerminalLayoutMode.tabs`): added when the user switches to tabs, removed when back to the panel; a project not
    /// listed uses the panel (`TerminalTabsViewModel+LayoutMode`).
    static let terminalTabsLayoutProjects = SettingsKey<[URL]>(name: "terminal.tabsLayoutProjects", defaultValue: [])
}
