import Foundation
import LiveCheckCore

/// V1.soak: a Kite-engine terminal in `projects/p1` prints a line every `Timing.soakLineIntervalArgument` seconds for
/// `Timing.soakDuration`. Every `Timing.soakSampleInterval`: the copy is alive, no new crash report of the copy's
/// executable, the output count advanced (read from the terminal's AX text), memory/CPU sampled and a screenshot
/// taken (none needs focus). Afterwards ⌃C and a marker command: the shell answers.
struct V1SoakCheck: Check {
    let id = "V1.soak"
    private static let tag = "soak"
    private static let project = "p1"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let reportsBefore = crashReports(context)
        var lines: [String] = []
        var findings: [String] = []
        do {
            try await workspace.openKiteProjects([Self.project])
            try await workspace.run(V1Ticker.command(tag: Self.tag, interval: Timing.soakLineIntervalArgument))
            try await soak(context, workspace, &lines, &findings)
            try await workspace.interrupt()
            let answers = try await workspace.shellAnswers(tag: "soak-done")
            if !answers {
                findings.append("the shell did not print its marker after ⌃C")
            }
        } catch {
            await workspace.endSession(stopping: context.copyIsAlive ? [Self.project] : [])
            throw error
        }
        let newReports = crashReports(context).subtracting(reportsBefore)
        if !newReports.isEmpty {
            findings.append("new crash report(s): " + newReports.sorted().joined(separator: ", "))
        }
        await workspace.endSession(stopping: [])
        let detail = lines.joined(separator: "; ")
        return findings.isEmpty ? .pass(detail) : .fail(findings.joined(separator: "; ") + " | " + detail)
    }

    @MainActor
    private func soak(
        _ context: CheckContext,
        _ workspace: V1Workspace,
        _ lines: inout [String],
        _ findings: inout [String]
    ) async throws {
        let clock = ContinuousClock()
        let end = clock.now.advanced(by: Timing.soakDuration)
        var last = 0
        while clock.now < end {
            let wait = min(Timing.soakSampleInterval, end - clock.now)
            try await Waiter.pause(wait)
            guard context.copyIsAlive else {
                findings.append("the copy died during the soak")
                throw HarnessError.copyDied
            }
            let count = V1Ticker.lastCount(in: workspace.terminalText, tag: Self.tag) ?? 0
            let sample = try await context.sample()
            let shot = await context.screenshot()
            lines.append("count \(count), \(sample?.summary ?? "no sample"), \(shot.url?.lastPathComponent ?? "-")")
            if count <= last {
                findings.append("output did not advance (\(last) → \(count))")
            }
            last = count
        }
    }

    /// Names of the user's crash reports of the copy's executable (listing only; contents never read).
    @MainActor
    private func crashReports(_ context: CheckContext) -> Set<String> {
        let manager = FileManager.default
        let folders = manager.urls(for: .libraryDirectory, in: .userDomainMask)
            .map { $0.appendingPathComponent("Logs/DiagnosticReports", isDirectory: true) }
        var names: Set<String> = []
        for folder in folders {
            // try?: a missing reports folder holds no crash report.
            let entries = (try? manager.contentsOfDirectory(atPath: folder.path)) ?? []
            names.formUnion(entries.filter { $0.hasPrefix(context.identity.executableName) })
        }
        return names
    }
}
