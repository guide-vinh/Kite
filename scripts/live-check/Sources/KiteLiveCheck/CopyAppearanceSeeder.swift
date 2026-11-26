import Foundation
import LiveCheckCore

/// Writes the launch's appearance (`Appearance.defaultsEntry`, the app's `appearance.mode`) into the copy's own domain
/// `com.kite.app.agentcheck` (refuses any other domain, never `com.kite.app`) and reads it back with `defaults export`;
/// a mismatch throws `copyVerificationFailed`, so `CopyLauncher` refuses the launch. Called before every launch and
/// relaunch (LC2 run 2, K: the launch argument alone left the dark launch light).
@MainActor
struct CopyAppearanceSeeder {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func force(_ appearance: Appearance) async throws {
        let identity = paths.identity
        let domain = identity.bundleID
        guard identity.isCopy(bundleID: domain), domain != identity.protectedBundleID else {
            throw HarnessError.safetyRefusal("refusing to write preferences of \(domain)")
        }
        let defaults = try tools.tool("defaults")
        _ = try await tools.shell.checked(defaults, appearance.defaultsEntry.writeArguments(domain: domain))
        let result = try await tools.shell.run(defaults, ["export", domain, "-"])
        let prefs = TerminalPrefs(exported: Data(result.output.utf8))
        guard result.succeeded, appearance.isStored(in: prefs) else {
            throw HarnessError.copyVerificationFailed(
                "\(Appearance.key) reads \(prefs.values[Appearance.key] ?? "nothing") in \(domain), "
                    + "not \(appearance.storedJSON)"
            )
        }
        console.line("appearance forced: \(Appearance.key) = \(appearance.storedJSON) in \(domain) (read back)")
    }
}
