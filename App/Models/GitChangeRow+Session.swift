import CoreKit

/// A "This session" row (FR-GIT-23): the same look as a Changes row, built from a session change. It is shown
/// without actions (`GitChangeRowView` with no `perform`), and its section is only its identity in the session list:
/// nothing stages, unstages or discards from there.
extension GitChangeRow {
    init(sessionChange change: GitSessionChange) {
        section = .unstaged
        path = change.path.displayString
        repositoryPath = change.path
        originalRepositoryPath = change.originalPath
        status = GitChangeStatus(sessionKind: change.kind)
        isSubmodule = false
        isMissingFromWorktree = change.kind == .deleted
        let name = Self.lastComponent(of: path)
        let folder = Self.parentDirectory(of: path)
        guard let original = change.originalPath?.displayString else {
            displayPath = path
            fileName = name
            directory = folder
            return
        }
        displayPath = Self.renameText(from: original, to: path)
        if Self.parentDirectory(of: original) == folder {
            fileName = Self.renameText(from: Self.lastComponent(of: original), to: name)
            directory = folder
        } else {
            fileName = displayPath
            directory = ""
        }
    }
}
