import Foundation
import LiveCheckCore

/// Sparkle off in the copy's preferences domain (`CopyUpdaterSettings`, brief LC2-p5 item 1): writes Kite's setting
/// and both Sparkle keys off into `com.kite.app.agentcheck` only (refuses any other domain, never `com.kite.app`), and
/// reads them back with the copy's Info.plist (`UpdaterOffReading`). `CopyLauncher` seeds before every launch, so a
/// cleanup of the domain between checks never turns the updater back on.
@MainActor
struct CopyUpdaterSeeder {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func seed() async throws {
        let domain = try copyDomain()
        let defaults = try tools.tool("defaults")
        for entry in CopyUpdaterSettings.defaultsEntries {
            _ = try await tools.shell.checked(defaults, entry.writeArguments(domain: domain))
        }
        console.line("updater off: wrote \(CopyUpdaterSettings.defaultsEntries.map(\.key).joined(separator: ", "))"
            + " = off into \(domain)")
    }

    /// The copy's plist and domain as read now; throws `copyVerificationFailed` unless everything reads off.
    @discardableResult
    func requireOff() async throws -> UpdaterOffReading {
        let reading = try await read()
        for line in reading.plistLines + reading.defaultsLines {
            console.line("updater read-back: \(line)")
        }
        guard reading.isOff else {
            throw HarnessError.copyVerificationFailed("Sparkle is not off in the copy: \(reading.summary)")
        }
        return reading
    }

    func read() async throws -> UpdaterOffReading {
        let domain = try copyDomain()
        let result = try await tools.shell.run(tools.tool("defaults"), ["export", domain, "-"])
        let exported = result.succeeded ? UpdaterOffReading.domain(from: Data(result.output.utf8)) : nil
        return UpdaterOffReading(
            plist: PlistReader.dictionary(at: paths.copyInfoPlist) ?? [:],
            defaults: exported ?? [:]
        )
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
