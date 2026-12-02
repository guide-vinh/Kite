import Darwin
import Foundation

/// The default coordinator hub (S53, the PO's ask): `Documents/Kite Hub`, used when no valid hub folder is stored.
/// The first candidate (`CoordinatorHub.defaultFolderCandidates`) that is a hub, or is a folder without `CLAUDE.md`,
/// or does not exist (then it is created, empty) wins; a project folder (its own `CLAUDE.md`, no hub marker) or a file
/// of that name is skipped, never written into. Off the main actor; the template is written by `HubTemplateWriting`.
struct CoordinatorDefaultHubLocator: Sendable {
    /// The user's Documents folder (`FileManager`); `nil` when the system has none. A temporary folder in tests.
    private let documents: @Sendable () -> URL?
    private let inspector: any CoordinatorHubFolderInspecting

    init(documents: @escaping @Sendable () -> URL?, inspector: any CoordinatorHubFolderInspecting) {
        self.documents = documents
        self.inspector = inspector
    }

    /// The app's locator: the account's Documents folder, inspected on disk.
    static func userDocuments() -> CoordinatorDefaultHubLocator {
        CoordinatorDefaultHubLocator(
            documents: { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first },
            inspector: FileManagerCoordinatorHubFolderInspector()
        )
    }

    /// The default hub folder, created when missing. Throws `.noDefaultFolder` without Documents or when every
    /// candidate is taken, `.writeFailed` when the folder cannot be created.
    @concurrent
    func folder() async throws(HubTemplateError) -> URL {
        guard let (candidate, exists) = await pick() else {
            throw .noDefaultFolder
        }
        if !exists {
            try Self.create(candidate)
        }
        return candidate
    }

    /// The folder `folder()` would return, without creating anything (the coordinator's introduction names it);
    /// `nil` where `folder()` throws `.noDefaultFolder`.
    @concurrent
    func plannedFolder() async -> URL? {
        await pick()?.folder
    }

    /// The first candidate that may be the hub, and whether it exists already.
    private func pick() async -> (folder: URL, exists: Bool)? {
        guard let documents = documents() else {
            return nil
        }
        for candidate in CoordinatorHub.defaultFolderCandidates(in: documents) {
            switch await inspector.state(of: candidate) {
            case .hub, .emptyCanBecomeHub:
                return (candidate, true)
            case .projectNotHub:
                continue
            case .missing:
                guard !Self.anythingExists(at: candidate) else {
                    continue // A file (or a dangling link) of that name: not ours to replace.
                }
                return (candidate, false)
            }
        }
        return nil
    }

    private static func create(_ folder: URL) throws(HubTemplateError) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            throw .writeFailed(path: folder.path(percentEncoded: false))
        }
    }

    /// Whether anything is at `url`, a dangling symbolic link included (not followed).
    private static func anythingExists(at url: URL) -> Bool {
        let path = url.path(percentEncoded: false)
        var info = stat()
        return lstat(path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path, &info) == 0
    }
}
