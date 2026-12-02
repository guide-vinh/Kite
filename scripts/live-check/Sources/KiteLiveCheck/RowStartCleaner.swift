import Foundation
import LiveCheckCore

/// Before each row: deletes the copy's remembered terminal tabs from its own domain (`RowStartCleanup`) and reads the
/// domain back with `defaults export`. Every row then opens its projects with one fresh tab, not tabs an earlier row
/// left behind (brief HARNESS3 item 2). Throws when a key is still stored or the domain is not the copy's.
@MainActor
struct RowStartCleaner {
    let context: CheckContext

    func clean() async throws {
        let domain = context.identity.bundleID
        let defaults = try context.tools.tool("defaults")
        for arguments in try RowStartCleanup.deleteArguments(domain: domain, identity: context.identity) {
            // The exit status is not checked: `defaults delete` exits 1 when the key is absent, the read-back decides.
            _ = try await context.tools.shell.run(defaults, arguments)
        }
        let result = try await context.tools.shell.run(defaults, ["export", domain, "-"])
        let leftovers = RowStartCleanup.leftovers(in: TerminalPrefs(exported: Data(result.output.utf8)))
        guard result.succeeded, leftovers.isEmpty else {
            throw HarnessError.copyVerificationFailed(
                "row start: \(leftovers.joined(separator: ", ")) still stored in \(domain) after the cleanup"
            )
        }
        context.log("row start: no remembered terminal tabs in \(domain)")
    }
}
