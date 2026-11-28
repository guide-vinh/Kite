import Foundation
import LiveCheckCore

/// Runs one parsed subcommand and maps its errors to the exit status (abort errors → 2, others → 3).
@MainActor
struct Dispatcher {
    let command: ParsedCommand
    let console: Console
    let catalog: CheckCatalog

    func execute() async -> RunExitStatus {
        if command.subcommand == .help {
            console.line(HelpText.usage)
            return .success
        }
        let tools = ToolBox()
        do {
            if command.subcommand == .guardSelftest {
                try await GuardSelfTest(identity: CopyIdentity(), console: console).run()
                return .success
            }
            let root = try await MainCheckout.resolve(override: command.root, tools: tools)
            let identity = CopyIdentity()
            let agentBase = AgentPaths.defaultAgentBase(identity: identity)
            let paths = AgentPaths(root: root, identity: identity, agentBase: agentBase)
            try ProtectedFolderGuard(folders: .current()).require(paths.agentFolder, role: "agent folder")
            console.line("main checkout: \(root.path)")
            console.line("agent folder: \(paths.agentFolder.path)")
            return try await execute(paths: paths, tools: tools)
        } catch {
            console.error("kite-live-check \(command.subcommand.rawValue): \(error.localizedDescription)")
            return (error as? HarnessError)?.isAbort == true ? .aborted : .setupError
        }
    }

    private func execute(paths: AgentPaths, tools: ToolBox) async throws -> RunExitStatus {
        switch command.subcommand {
        case .prepare:
            try await CopyPreparer(paths: paths, tools: tools, console: console).prepare(source: sourceApp())
        case .fixtures:
            try await FixtureBuilder(paths: paths, tools: tools, console: console).build()
        case .cleanup:
            try await CopyCleaner(paths: paths, tools: tools, console: console).clean()
        case .dryRun:
            let dryRun = DryRun(paths: paths, tools: tools, console: console, engine: command.engine)
            return try await dryRun.execute(app: sourceApp())
        case .run:
            let run = LiveRun(command: command, paths: paths, tools: tools, console: console, catalog: catalog)
            return try await run.execute(app: sourceApp(), lockOwner: command.lockOwner ?? "")
        case .explore:
            let explore = ExploreCommand(command: command, paths: paths, tools: tools, console: console)
            return try await explore.execute(app: sourceApp())
        case .axSmoke:
            let smoke = AXSmokeCommand(command: command, paths: paths, tools: tools, console: console)
            return try await smoke.execute(app: sourceApp())
        case .guardSelftest, .help:
            break
        }
        return .success
    }

    private func sourceApp() throws -> URL {
        guard let app = command.app else { throw HarnessError.sourceAppInvalid("no --app given") }
        let url = URL(fileURLWithPath: app, isDirectory: true).standardizedFileURL
        guard FileManager.default.fileExists(atPath: url.appendingPathComponent("Contents/Info.plist").path) else {
            throw HarnessError.sourceAppInvalid("\(url.path) is not an app bundle")
        }
        return url
    }
}
