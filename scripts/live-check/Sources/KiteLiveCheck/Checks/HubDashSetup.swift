import Foundation
import LiveCheckCore

/// HUB.dash's setup and cleanup (HUBV2): the fixture hub and projects (`HubDashFixture`), the copy's preferences
/// (the hub as the coordinator's folder, the dashboard hidden there, one restored tab tagged as the coordinator's),
/// a relaunch so the copy reads them, and the stub put first on PATH in that tab. Before anything can type `claude`
/// there, `claude` must resolve to the stub in that shell (`command -v`, which also names an alias or a function), so
/// the coordinator's line Kite types can never start the real tool.
@MainActor
struct HubDashSetup {
    let context: CheckContext
    let workspace: V1Workspace

    var root: URL {
        context.fixture(HubDashFixture.folder).standardizedFileURL
    }

    /// The hub folder with its symlinks resolved (`/var` → `/private/var`), as the copy names an opened project
    /// (`Project.url`): the dashboard compares the stored coordinator folder with it path for path (live0110 fix run:
    /// "not the hub's window" while the stored folder said /var/…).
    var hub: URL {
        root.appendingPathComponent(HubDashFixture.hubName, isDirectory: true).resolvingSymlinksInPath()
    }

    var layout: AgentStubLayout {
        AgentStubLayout(paths: context.paths)
    }

    /// Writes the fixtures and the preferences, relaunches the copy and opens the hub with its restored tab.
    func prepare() async throws {
        try writeFixtures()
        try await workspace.useKiteEngine()
        try await write(HubDashFixture.coordinatorFolderKey, .data(HubDashFixture.coordinatorFolderJSON(hub: hub)))
        try await write(HubDashFixture.hiddenHubsKey, .data(HubDashFixture.hiddenHubsJSON(hub: hub)))
        try await write(HubDashFixture.openTabsKey, .data(HubDashFixture.openTabsJSON(hub: hub)))
        try await context.relaunch(opening: [hub])
        guard try await Waiter.until(
                  timeout: Timing.projectOpenTimeout,
                  { workspace.isShowing(HubDashFixture.hubName) }
              ),
              try await workspace.waitForTerminal()
        else { throw V1CheckError.notFound("the fixture hub with a Kite terminal after the relaunch") }
    }

    /// Puts the stub first on PATH in the restored coordinator tab and proves `claude` resolves to it there; turns
    /// the stub's echo on for the coordinator's session name.
    func armStub() async throws -> Bool {
        let script = layout.script(.claude).path
        guard FileManager.default.isExecutableFile(atPath: script), layout.problem() == nil else {
            throw HarnessError.safetyRefusal("no usable claude stub at \(script)")
        }
        try await workspace.run(AgentStubCommand.exportPath(layout))
        try await workspace.run(AgentStubCommand.whichLine)
        _ = try await workspace.waitForText { AgentStubCommand.resolvedPaths(in: $0).count >= 2 }
        let resolved = AgentStubCommand.resolvedPaths(in: workspace.terminalText)
        context.log("claude resolves to \(resolved.first ?? "nothing") in the coordinator tab")
        guard resolved.first == script else {
            return false
        }
        try cue(.echo, sequence: 1)
        return true
    }

    func cue(_ cue: AgentStubCue, sequence: Int) throws {
        let file = layout.cueFile(name: HubDashFixture.coordinatorSession)
        try Data(cue.fileText(sequence: sequence).utf8).write(to: file, options: .atomic)
    }

    /// Deletes the seeded preferences, the cue file and the fixtures; errors are logged, not thrown.
    func cleanUp() async {
        for key in HubDashFixture.seededKeys {
            do {
                try await defaults(["delete", context.identity.bundleID, key])
            } catch {
                context.log("defaults delete \(key): \(error.localizedDescription)")
            }
        }
        for url in [layout.cueFile(name: HubDashFixture.coordinatorSession), root]
            where FileManager.default.fileExists(atPath: url.path)
        {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                context.log("cleanup \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
    }

    private func writeFixtures() throws {
        guard context.paths.isInsideAgentFolder(root) else {
            throw HarnessError.safetyRefusal("fixture folder \(root.path) is outside the agent folder")
        }
        if FileManager.default.fileExists(atPath: root.path) {
            try FileManager.default.removeItem(at: root)
        }
        for (path, text) in HubDashFixture.files() {
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: url)
        }
    }

    private func write(_ key: String, _ value: DefaultsValue) async throws {
        try await defaults(DefaultsEntry(key: key, value: value).writeArguments(domain: context.identity.bundleID))
    }

    private func defaults(_ arguments: [String]) async throws {
        try CleanupPathPolicy(identity: context.identity).validate(context.identity.bundleID)
        let result = try await context.tools.shell.run(context.tools.tool("defaults"), arguments)
        context.log("defaults \(arguments.prefix(3).joined(separator: " ")): exit \(result.status)")
    }
}
