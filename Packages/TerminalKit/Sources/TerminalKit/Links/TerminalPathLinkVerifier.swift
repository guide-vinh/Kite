import Foundation
import TerminalCore

/// Whether a ⌘-hovered agent tool path or bare path opens in the editor (step 50 X4b, FR-TERM-55), shared by both
/// engines' hover. Such a candidate is underlined only once `TerminalPathLocationResolver` found it as an existing file
/// inside the project; the check runs off the main actor, once per hovered location, and `onResult` asks the view
/// to look again when it found one. Main actor only; nothing is logged.
@MainActor
final class TerminalPathLinkVerifier {
    /// Called on the main actor when a check found that the location it checked opens; the view refreshes its hover.
    var onResult: (@MainActor () -> Void)?
    /// The check under way or last finished (tests wait on it).
    private(set) var checkTask: Task<Void, Never>?
    private var checked: TerminalPathLocation?
    private var opens = false

    /// True when `location` was checked and opens in the editor. A location not checked yet starts its check and
    /// answers false until `onResult`.
    func opensInEditor(
        _ location: TerminalPathLocation,
        projectRoot: String?,
        shellFolder: @escaping @MainActor () async -> URL?
    ) -> Bool {
        if checked == location {
            return opens
        }
        reset()
        checked = location
        checkTask = Task { [weak self] in
            let folder = await shellFolder()
            let action = await TerminalPathLocationResolver.action(
                for: location, shellFolder: folder, projectRoot: projectRoot, skipsAutomounts: true
            )
            guard !Task.isCancelled, let self, checked == location, case .openInEditor = action else {
                return
            }
            opens = true
            onResult?()
        }
        return false
    }

    /// Forgets the checked location (the pointer left it, or ⌘ was released): hovering it again checks it again, so a
    /// file the agent wrote meanwhile is found.
    func reset() {
        checkTask?.cancel()
        checked = nil
        opens = false
    }
}
