import Foundation
import LiveCheckCore

/// `cleanup`: quits the copy by its verified PID (from the PID file), deletes its preferences domain and files, saved
/// state, caches and LaunchServices registration, then the copy. Every deleted path comes from `CopyIdentity` and
/// passes `CleanupPathPolicy`. Problems are collected and reported; a refusal stops before anything is deleted.
@MainActor
struct CopyCleaner {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func clean() async throws {
        try await clean(removingCopy: true)
    }

    /// Before a run: the copy's leftover preferences and state go, the freshly prepared copy stays.
    func cleanStaleState() async throws {
        try await clean(removingCopy: false)
    }

    private func clean(removingCopy: Bool) async throws {
        console.step(removingCopy ? "cleanup" : "cleanup of stale state")
        var problems: [String] = []
        try await quitRecordedCopy(&problems)
        let plan = CleanupPlan(identity: paths.identity, home: FileManager.default.homeDirectoryForCurrentUser)
        let targets = try plan.targets(listings: listings(plan))
        try await deleteDefaults()
        for target in targets {
            remove(target, &problems)
        }
        if removingCopy {
            try await unregisterAndDeleteCopy(&problems)
            removeStubs(&problems)
        }
        guard problems.isEmpty else { throw HarnessError.cleanupIncomplete(problems) }
        console.line("cleanup: done")
    }

    private func quitRecordedCopy(_ problems: inout [String]) async throws {
        let pidFile = paths.pidFile
        guard let text = try? String(contentsOf: pidFile, encoding: .utf8) else {
            // try?: a missing PID file just means no run launched the copy; nothing to quit.
            console.line("cleanup: no PID file")
            return
        }
        guard let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            problems.append("PID file \(pidFile.path) holds no PID")
            return
        }
        if try await !CopyTerminator(identity: paths.identity, console: console).quitForCleanup(pid: pid) {
            problems.append("pid \(pid) is still running")
            return
        }
        try FileManager.default.removeItem(at: pidFile)
    }

    private func listings(_ plan: CleanupPlan) -> [URL: [String]] {
        var result: [URL: [String]] = [:]
        for folder in plan.prefixFolderURLs {
            // try?: a Library folder that does not exist has no entries of the copy.
            result[folder] = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        }
        return result
    }

    private func deleteDefaults() async throws {
        let domain = paths.identity.bundleID
        try CleanupPathPolicy(identity: paths.identity).validate(domain)
        let result = try await tools.shell.run(tools.tool("defaults"), ["delete", domain])
        console.line("cleanup: defaults delete \(domain): " + (result.succeeded ? "deleted" : "no domain (fine)"))
    }

    /// The AI tool stubs (`AgentStubBuilder`), only inside the agent folder.
    private func removeStubs(_ problems: inout [String]) {
        do {
            try AgentStubBuilder(paths: paths, tools: tools, console: console).remove()
            console.line("cleanup: agent stubs removed")
        } catch {
            problems.append("could not remove the agent stubs: \(error.localizedDescription)")
        }
    }

    private func remove(_ url: URL, _ problems: inout [String]) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
            console.line("cleanup: removed \(url.path)")
        } catch {
            problems.append("could not remove \(url.path): \(error.localizedDescription)")
        }
    }

    private func unregisterAndDeleteCopy(_ problems: inout [String]) async throws {
        let copy = paths.copyApp
        guard FileManager.default.fileExists(atPath: copy.path) else {
            console.line("cleanup: no copy at \(copy.path)")
            return
        }
        try CleanupPathPolicy(identity: paths.identity).validate(copy.path)
        let plistID = PlistReader.bundleID(at: paths.copyInfoPlist)
        guard paths.isInsideAgentFolder(copy), plistID == nil || plistID == paths.identity.bundleID else {
            throw HarnessError.safetyRefusal("\(copy.path) is not the copy (bundle id \(plistID ?? "none"))")
        }
        if let lsregister = tools.lsregister() {
            let result = try await tools.shell.run(lsregister, ["-u", copy.path])
            console
                .line("cleanup: lsregister -u: " + (result.succeeded ? "OK" : "exit \(result.status) (not registered)"))
        } else {
            console.line("cleanup: lsregister not found in CoreServices; skipped unregistering")
        }
        remove(copy, &problems)
    }
}
