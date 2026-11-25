import Foundation
import LiveCheckCore

/// `--engine`: writes `terminal.engine` (`TerminalEngine.defaultsEntry`) into the copy's own domain
/// `com.kite.app.agentcheck` (refuses any other domain, never `com.kite.app`) and reads it back with
/// `defaults export`; a mismatch throws `copyVerificationFailed`, so `CopyLauncher` refuses the launch. `CopyLauncher`
/// forces it before every launch and relaunch, after `CopyUpdaterSeeder`.
@MainActor
struct CopyEngineSeeder {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func force(_ engine: TerminalEngine) async throws {
        let domain = try copyDomain()
        let defaults = try tools.tool("defaults")
        _ = try await tools.shell.checked(defaults, engine.defaultsEntry.writeArguments(domain: domain))
        let result = try await tools.shell.run(defaults, ["export", domain, "-"])
        let prefs = TerminalPrefs(exported: Data(result.output.utf8))
        guard result.succeeded, engine.isStored(in: prefs) else {
            throw HarnessError.copyVerificationFailed(
                "\(TerminalEngine.key) reads \(TerminalEngine.storedText(in: prefs)) in \(domain), "
                    + "not \(engine.storedJSON)"
            )
        }
        console.line("engine forced: \(TerminalEngine.key) = \(engine.storedJSON) in \(domain) (read back)")
    }

    private func copyDomain() throws -> String {
        let identity = paths.identity
        let domain = identity.bundleID
        guard identity.isCopy(bundleID: domain), domain != identity.protectedBundleID else {
            throw HarnessError.safetyRefusal("refusing to write preferences of \(domain)")
        }
        return domain
    }
}
