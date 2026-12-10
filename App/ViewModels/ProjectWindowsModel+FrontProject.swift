import Foundation

extension ProjectWindowsModel {
    /// The active project of the project window that was key last (the menu bar's New AI Session, step 51); `nil`
    /// when no project window has a view.
    var frontProject: URL? {
        currentWindow.flatMap { activeProject(in: $0) }
    }
}
