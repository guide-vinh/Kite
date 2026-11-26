import Foundation

/// The one title rule of a project window, shared by `V1Workspace` and `TerminalDriver`: the window shows `project`
/// when its title is the folder name, or "<file> — <folder>" while a file is open (`editor.window.title`).
public enum ProjectWindowTitle {
    public static func shows(_ title: String?, project: String) -> Bool {
        guard let title else { return false }
        return title == project || title.hasSuffix(" — \(project)")
    }
}
