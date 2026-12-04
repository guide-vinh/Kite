import Foundation
@testable import Kite

/// `OpenedFileInspecting` without the disk: every URL is an existing, readable file already in canonical form, in an
/// ordinary folder, unless `failures` names its error or `broadFolders` marks its folder as too broad; `repositories`
/// are git working tree roots, the deepest one holding the file is its `repositoryRoot`.
struct FakeOpenedFileInspector: OpenedFileInspecting {
    var failures: [URL: FileOpenError] = [:]
    var broadFolders: Set<URL> = []
    var repositories: [URL] = []

    func inspect(_ url: URL) async throws(FileOpenError) -> OpenedFile {
        if let failure = failures[url] {
            throw failure
        }
        let folder = url.deletingLastPathComponent()
        return OpenedFile(
            url: url, folder: folder, isFolderTooBroad: broadFolders.contains(folder),
            repositoryRoot: ProjectRootMatch.deepest(containing: url, among: repositories)
        )
    }
}
