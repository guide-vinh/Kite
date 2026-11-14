import CoreKit
import Foundation

/// In-memory `TerminalScrollbackStoring`: the saved texts by id, and every call, for the restore flow tests. Each save
/// is dated with `now` (a fixed clock the test moves), returned by `take` as the real store reads its header.
actor FakeTerminalScrollbackStore: TerminalScrollbackStoring {
    /// 11 Nov 2026, 09:41 UTC: the date of `files` given to `init` and of saves until a test moves `now`.
    static let firstSave = Date(timeIntervalSince1970: 1_794_390_060)

    private(set) var files: [UUID: String] = [:]
    private(set) var savedAt: [UUID: Date] = [:]
    private(set) var now = FakeTerminalScrollbackStore.firstSave
    private(set) var saveCount = 0
    private(set) var takenIDs: [UUID] = []
    private(set) var removedIDs: Set<UUID> = []
    private(set) var orphanSweeps: [Set<UUID>] = []
    /// When set, `save` throws it (a full disk, a folder that cannot be made).
    private var saveError: TerminalScrollbackError?

    init(files: [UUID: String] = [:]) {
        self.files = files
        savedAt = files.mapValues { _ in Self.firstSave }
    }

    func setNow(_ date: Date) {
        now = date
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
        savedAt[id] = now
    }

    func take(id: UUID) -> TerminalSavedScrollback? {
        takenIDs.append(id)
        guard let text = files.removeValue(forKey: id), let date = savedAt.removeValue(forKey: id) else {
            return nil
        }
        return TerminalSavedScrollback(text: text, savedAt: date)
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
