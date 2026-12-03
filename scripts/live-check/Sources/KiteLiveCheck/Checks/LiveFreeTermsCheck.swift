import ApplicationServices
import Foundation
import LiveCheckCore

/// LF.terms (LIVEFREE): relaunch without the terms accepted, the Terms sheet shows with Accept and Quit Kite, Accept
/// (AXPress) closes it, and terms.acceptedVersion is then in the copy's own domain. The next check's relaunch
/// pre-accepts again.
struct LiveFreeTermsCheck: Check {
    let id = "LF.terms"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        try await deleteAcceptance(context)
        try await context.relaunch(acceptsTerms: false)
        _ = try await Waiter.until(timeout: Timing.liveFreeTermsWait) {
            button(LiveFreeLabels.termsDefaultButton, context) != nil
        }
        let accept = button(LiveFreeLabels.termsDefaultButton, context)
        verdict.require(accept != nil, "the Terms sheet shows its Accept button", seen: accept?.label ?? "none")
        let quit = button(LiveFreeLabels.termsQuitButton, context)
        verdict.require(quit != nil, "and its Quit Kite button", seen: quit?.label ?? "none")
        _ = await context.screenshot()
        guard let accept else { return verdict.outcome }
        try context.gate.press(accept)
        let closed = try await Waiter.until(timeout: Timing.liveFreeTermsWait) {
            button(LiveFreeLabels.termsDefaultButton, context) == nil
        }
        verdict.require(closed, "Accept (AXPress) closes the sheet", seen: closed ? "closed" : "still shown")
        verdict.require(context.copyIsAlive, "the copy keeps running", seen: context.copyIsAlive ? "running" : "gone")
        let stored = try await acceptance(context)
        verdict.require(stored != nil, "terms.acceptedVersion is set in the copy's domain", seen: stored ?? "absent")
        context.resultScreenshot = await context.screenshot()
        return verdict.outcome
    }

    @MainActor
    private func button(_ identifier: String, _ context: CheckContext) -> AXElement? {
        for window in context.app.windows {
            if let found = AXSearch.first(AXQuery(identifier: identifier), under: window) {
                return found
            }
        }
        return nil
    }

    @MainActor
    private func deleteAcceptance(_ context: CheckContext) async throws {
        let domain = context.identity.bundleID
        try CleanupPathPolicy(identity: context.identity).validate(domain)
        let result = try await context.tools.shell.run(
            context.tools.tool("defaults"), ["delete", domain, TermsPreAcceptance.key]
        )
        context.log("defaults delete \(domain) \(TermsPreAcceptance.key): exit \(result.status)")
    }

    /// The stored value as `defaults read` prints it; `nil` when absent.
    @MainActor
    private func acceptance(_ context: CheckContext) async throws -> String? {
        let result = try await context.tools.shell.run(
            context.tools.tool("defaults"), ["read", context.identity.bundleID, TermsPreAcceptance.key]
        )
        let text = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.status == 0 && !text.isEmpty ? text : nil
    }
}
