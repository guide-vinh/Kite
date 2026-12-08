import Darwin
import Foundation
import LiveCheckCore

/// HUBICON: the steps that change the hub folder and read which Claude sessions run in it. Hubs are fixture folders.
///
///     hubfolder <path under the fixtures folder> (stores it as Settings → Coordinator folder does: the same key,
///         written into the running copy's own preferences domain; symlinks resolved, as the folder picker gives them)
///     expect-claudes <count> <path under the fixtures folder> (claude stubs under the copy whose own folder it is)
///     expect-coordinator <value|none> (the VoiceOver value of the rail's Coordinator tile: its state)
extension Audit3Steps {
    func runHubSession(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "hubfolder": try await storeHubFolder(rest)
        case "expect-claudes":
            let parts = rest.split(separator: " ", maxSplits: 1).map(String.init)
            guard parts.count == 2, let count = Int(parts[0]) else {
                throw EditorCheckError.notFound("expect-claudes needs `<count> <folder>`")
            }
            let rows = try await claudeStubs(in: hubFixture(parts[1]))
            verdict.expect(rows.count == count, "\(count) Claude session(s) in \(parts[1]) (is \(rows.count): \(rows))")
        case "expect-coordinator":
            let wanted = rest == "none" ? "" : rest
            var value: String?
            let matched = try await Waiter.until(timeout: Timing.attentionStateWait) {
                value = find("AXButton:Coordinator", prefix: false, pressable: true).map { $0.valueText ?? "" }
                return value == wanted
            }
            verdict.expect(matched, "the Coordinator tile says \(rest) (is: \(value ?? "no tile"))")
        default: return try await runUsage(verb, rest, verdict: &verdict)
        }
        return true
    }

    /// An existing folder inside the agent folder: a missing one would send the copy to the default hub in Documents.
    private func hubFixture(_ path: String) throws -> URL {
        let url = context.fixture(path)
        var isFolder: ObjCBool = false
        guard context.paths.isInsideAgentFolder(url),
              FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue
        else { throw HarnessError.safetyRefusal("\(url.path) is not a folder inside the agent folder") }
        return url.resolvingSymlinksInPath()
    }

    private func storeHubFolder(_ path: String) async throws {
        let hub = try hubFixture(path)
        let marker = hub.appending(path: ".claude/skills/\(HubDashFixture.coordinatorSession)/SKILL.md")
        guard FileManager.default.fileExists(atPath: marker.path) else {
            throw HarnessError.safetyRefusal("hubfolder: \(hub.path) has no hub marker")
        }
        let entry = try DefaultsEntry(
            key: HubDashFixture.coordinatorFolderKey, value: .data(HubDashFixture.coordinatorFolderJSON(hub: hub))
        )
        try CleanupPathPolicy(identity: context.identity).validate(context.identity.bundleID)
        _ = try await context.tools.shell.checked(
            context.tools.tool("defaults"), entry.writeArguments(domain: context.identity.bundleID)
        )
        context.log("hub folder stored: \(path)")
    }

    /// The arguments (without the folders) of the copy's claude stubs whose working folder is `folder`.
    private func claudeStubs(in folder: URL) async throws -> [String] {
        let script = AgentStubLayout(paths: context.paths).script(.claude).path
        let wanted = Self.realPath(folder.path)
        return try await V1Workspace(context: context).processTree().descendants(of: context.pid).compactMap { row in
            guard let range = row.arguments.range(of: script), Self.workingFolder(of: row.pid) == wanted else {
                return nil
            }
            return "\(row.pid) claude\(row.arguments[range.upperBound...])"
        }
    }

    private static func realPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    private static func workingFolder(of pid: Int32) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        return withUnsafeBytes(of: info.pvi_cdir.vip_path) { bytes in
            String(bytes: bytes.prefix { $0 != 0 }, encoding: .utf8)
        }
    }
}
