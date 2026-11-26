import Foundation
import LiveCheckCore

/// `dry-run`: prepare (Sparkle keys of the copy's plist read back off) + updater-off (the copy's preferences domain
/// seeded as before every launch and read back off, `CopyUpdaterSeeder`) + engine (only with `--engine`:
/// `CopyEngineSeeder`, as before every launch) + fixtures + guard-selftest + cleanup, with a
/// summary. Launches nothing and sends no input.
/// Cleanup runs even when an earlier step failed.
@MainActor
struct DryRun {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console
    /// `--engine`: also forced into the copy's domain and read back, as before every launch of a run.
    var engine: TerminalEngine?

    func execute(app source: URL) async -> RunExitStatus {
        var results: [(String, String?)] = []
        await results.append(step("prepare") {
            try await CopyPreparer(paths: paths, tools: tools, console: console).prepare(source: source)
        })
        await results.append(step("updater-off") {
            let seeder = CopyUpdaterSeeder(paths: paths, tools: tools, console: console)
            try await seeder.seed()
            let reading = try await seeder.requireOff()
            console.line("updater-off: Sparkle off in the copy (\(reading.summary))")
        })
        if let engine {
            await results.append(step("engine") {
                try await CopyEngineSeeder(paths: paths, tools: tools, console: console).force(engine)
            })
        }
        await results.append(step("fixtures") {
            try await FixtureBuilder(paths: paths, tools: tools, console: console).build()
        })
        await results.append(step("guard-selftest") {
            try await GuardSelfTest(identity: paths.identity, console: console).run()
        })
        await results.append(step("cleanup") {
            try await CopyCleaner(paths: paths, tools: tools, console: console).clean()
            guard !FileManager.default.fileExists(atPath: paths.copyApp.path) else {
                throw HarnessError.cleanupIncomplete(["the copy still exists"])
            }
            console.line("cleanup: copy removed (\(paths.copyApp.path) absent)")
        })
        console.step("dry-run summary")
        for (name, failure) in results {
            console.line("\(failure == nil ? "OK  " : "FAIL") \(name)\(failure.map { ": \($0)" } ?? "")")
        }
        let failed = results.contains { $0.1 != nil }
        console.line("dry-run: " + (failed ? "FAILED" : "OK (nothing launched, no input sent)"))
        return failed ? .setupError : .success
    }

    private func step(_ name: String, _ body: () async throws -> Void) async -> (String, String?) {
        do {
            try await body()
            return (name, nil)
        } catch {
            console.error("\(name): \(error.localizedDescription)")
            return (name, error.localizedDescription)
        }
    }
}
