import CoreKit
import Foundation

/// In-memory `TerminalScrollbackStoring`: the saved texts by id, and every call, for the restore flow tests.
actor FakeTerminalScrollbackStore: TerminalScrollbackStoring {
    private(set) var files: [UUID: String] = [:]
    private(set) var saveCount = 0
    private(set) var takenIDs: [UUID] = []
    private(set) var removedIDs: Set<UUID> = []
    private(set) var orphanSweeps: [Set<UUID>] = []
    /// When set, `save` throws it (a full disk, a folder that cannot be made).
    private var saveError: TerminalScrollbackError?

    init(files: [UUID: String] = [:]) {
        self.files = files
    }

    func failSaves(with error: TerminalScrollbackError?) {
        saveError = error
    }

    func save(_ text: String, id: UUID) throws(TerminalScrollbackError) {
        saveCount += 1
        if let saveError {
            throw saveError
        }
        files[id] = text
    }

    func take(id: UUID) -> String? {
        takenIDs.append(id)
        return files.removeValue(forKey: id)
    }

    func remove(ids: Set<UUID>) {
        removedIDs.formUnion(ids)
        for id in ids {
            files[id] = nil
        }
    }

    func removeOrphans(keeping ids: Set<UUID>) {
        orphanSweeps.append(ids)
        files = files.filter { ids.contains($0.key) }
    }
}
