import Foundation
import LiveCheckCore

/// `explore`'s lock: `<agent folder>/explore.lock`, taken with a non-recursive `mkdir` (atomic), holding the owner
/// text. Refused when the folder exists. Released only by the explore that took it.
@MainActor
struct ExploreLock {
    let paths: AgentPaths

    func take(owner: String) throws {
        let trimmed = owner.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw HarnessError.exploreLockTaken("--owner is empty") }
        let manager = FileManager.default
        try manager.createDirectory(at: paths.agentFolder, withIntermediateDirectories: true)
        do {
            try manager.createDirectory(at: paths.exploreLock, withIntermediateDirectories: false)
        } catch {
            // try?: an unreadable owner file only changes the message.
            let holder = (try? String(contentsOf: paths.exploreLockOwner, encoding: .utf8)) ?? "unknown"
            throw HarnessError.exploreLockTaken(
                "\(paths.exploreLock.path) exists (owner: \(holder.trimmingCharacters(in: .whitespacesAndNewlines)))"
            )
        }
        try Data("\(trimmed)\n".utf8).write(to: paths.exploreLockOwner, options: .atomic)
    }

    func release() throws {
        let lock = paths.exploreLock
        guard paths.isInsideAgentFolder(lock), lock.lastPathComponent == "explore.lock" else {
            throw HarnessError.safetyRefusal("\(lock.path) is not the explore lock")
        }
        try FileManager.default.removeItem(at: lock)
    }
}
