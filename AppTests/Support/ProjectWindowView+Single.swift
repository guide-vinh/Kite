import Foundation
@testable import Kite
import os

extension ProjectWindowView {
    /// A project window that holds `url` alone, in a windows model of its own (nothing persisted): the shape of every
    /// project window before brief 42c, for the tests and renders that host one window.
    init(
        url: URL,
        picker: ProjectPickerViewModel,
        workspaces: WorkspaceRegistry,
        rail: ProjectRailViewModel? = nil,
        projectSwitcher: ProjectSwitcherViewModel? = nil
    ) {
        let windows = ProjectWindowsModel(store: nil, logger: Logger(subsystem: "kite.tests", category: "Windows"))
        self.init(
            windowID: windows.makeWindow(with: url), windows: windows, picker: picker, workspaces: workspaces,
            rail: rail, projectSwitcher: projectSwitcher
        )
    }
}
