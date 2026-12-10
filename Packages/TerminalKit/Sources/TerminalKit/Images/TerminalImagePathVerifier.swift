import Foundation
import TerminalCore

/// Whether a ⌘-hovered image path names an existing image (G11, FR-TERM-100), shared by both engines' hover: it is
/// underlined only once `TerminalImagePathResolver` found the file, under the candidate that named it (a path with
/// spaces is underlined whole only when that reading exists). The check runs off the main actor, once per hovered
/// path; `onResult` asks the view to look again when it found one. Main actor only; nothing is logged. A second one
/// checks folder paths the same way (FOLDERLINK, `TerminalFolderPathResolver`).
@MainActor
final class TerminalImagePathVerifier {
    /// Finds what a path names, off the main actor and without mounting anything.
    typealias Resolve = @Sendable (
        TerminalImagePath, TerminalImagePathResolver.Folders
    ) async -> TerminalImagePathResolver.Resolution?

    /// Called on the main actor when a check found the hovered path; the view refreshes its hover.
    var onResult: (@MainActor () -> Void)?
    /// The check under way or last finished (tests wait on it).
    private(set) var checkTask: Task<Void, Never>?
    private var checked: TerminalImagePath?
    private var found: TerminalImagePath.Candidate?
    private let resolve: Resolve

    init(resolve: @escaping Resolve = {
        await TerminalImagePathResolver.resolution(of: $0, in: $1, skipsAutomounts: true)
    }) {
        self.resolve = resolve
    }

    /// The candidate of `image` to underline: the one naming an existing image once checked; `nil` before that (a
    /// check starts and answers through `onResult`) or when none exists.
    func shownCandidate(
        _ image: TerminalImagePath,
        projectRoot: String?,
        shellFolder: @escaping @MainActor () async -> URL?
    ) -> TerminalImagePath.Candidate? {
        if checked == image {
            return found
        }
        reset()
        checked = image
        let home = FileManager.default.homeDirectoryForCurrentUser
        checkTask = Task { [weak self, resolve] in
            let folders = await TerminalImagePathResolver.Folders(
                shellFolder: shellFolder(), projectRoot: projectRoot, home: home
            )
            let resolution = await resolve(image, folders)
            guard !Task.isCancelled, let self, checked == image, let resolution, resolution.fileExists else {
                return
            }
            found = resolution.candidate
            onResult?()
        }
        return nil
    }

    /// Forgets the checked path (the pointer left it, or ⌘ was released): hovering it again checks it again, so an
    /// image the agent wrote meanwhile is found.
    func reset() {
        checkTask?.cancel()
        checked = nil
        found = nil
    }
}
