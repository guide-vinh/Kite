import AppKit
import ApplicationServices
import Foundation
import UX1CheckCore

/// The live run: gates, copy, fixtures, the three sessions, cleanup, evidence. Started only by run.sh, which holds
/// the heavy lock for the whole run.
@MainActor
final class LiveRun {
    let paths: ToolArguments.Paths
    let evidence: URL
    let work: URL
    let runner = CheckRunner()
    var header: [String] = []

    init(paths: ToolArguments.Paths, now: Date = Date()) {
        self.paths = paths
        evidence = URL(fileURLWithPath: paths.evidence)
        work = URL(fileURLWithPath: PathSafety.workFolder(timestamp: PathSafety.timestamp(now)))
    }

    func start() -> Int32 {
        let go = GoGate.decide(path: paths.goFile, exists: FileManager.default.fileExists(atPath: paths.goFile))
        if case let .refuse(why) = go {
            print("REFUSED: \(why)")
            return 4
        }
        do {
            try FileManager.default.createDirectory(at: evidence, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        } catch {
            print("REFUSED: cannot create \(evidence.path) or \(work.path): \(error.localizedDescription)")
            return 4
        }
        header = [
            "started \(Date())",
            "source app \(paths.app)",
            "work folder \(work.path)",
            "evidence \(evidence.path)",
        ]
        guard AXIsProcessTrusted() else {
            runner.note("needs Accessibility permission for the process running the tool (System Settings > Privacy & "
                + "Security > Accessibility): no AX read and no event is possible, nothing was launched")
            return finish(reasonIfMissing: "needs Accessibility permission for the process running the tool")
        }
        let pointer = CGEvent(source: nil)?.location
        defer {
            if let pointer {
                CGWarpMouseCursorPosition(pointer)
            }
        }
        do {
            try sessions()
        } catch {
            runner.note("run aborted: \(error)")
        }
        removeWork()
        return finish(reasonIfMissing: "not run (see the run notes)")
    }

    private func sessions() throws {
        let copy = try CopyMaker.make(source: URL(fileURLWithPath: paths.app), work: work)
        runner.note("copy ready: \(copy.lastPathComponent), bundle id \(BundleRename.copyBundleID), ad hoc signed")
        let fixtures = FixtureMaker(work: work, home: FileManager.default.homeDirectoryForCurrentUser.path)
        try fixtures.makeAll()
        let shellsOK = verifyShells(fixtures)
        let screens = Screens(evidence: evidence)
        // A session that cannot start is noted and the next one still runs (its checks stay "not run").
        attempt(.oneWindow, copy: copy, fixtures: fixtures, screens: screens) { live in
            S1Checks.run(live, runner, shellsOK: shellsOK)
        }
        attempt(.twoWindows, copy: copy, fixtures: fixtures, screens: screens) { live in
            runner.run("L13", live: live) {
                try TwoWindowCheck.run(live, l1: runner.log("L1"), l13: runner.log("L13"))
            }
        }
        attempt(.noAITool, copy: copy, fixtures: fixtures, screens: screens) { live in
            guard shellsOK else { return runner.log("L8").add(.blocked("L8-S3", "fixture shells did not verify")) }
            runner.run("L8", live: live) { try L8AISessionCheck.run(live, runner.log("L8"), toolExists: false) }
        }
        if let refused = screens.refused {
            runner.note(refused)
        }
    }

    private func attempt(
        _ kind: LaunchSession, copy: URL, fixtures: FixtureMaker, screens: Screens, _ checks: (Live) -> Void
    ) {
        do {
            try session(kind, copy: copy, fixtures: fixtures, screens: screens, checks)
        } catch {
            runner.note("session \(kind.rawValue) did not start: \(error)")
        }
    }

    /// One launch: fresh preferences, the session's projects, its checks, then quit by PID and delete the copy's data.
    private func session(
        _ kind: LaunchSession, copy: URL, fixtures: FixtureMaker, screens: Screens, _ checks: (Live) -> Void
    ) throws {
        guard !runner.stopped else { return }
        let projects = RunPlan.projects(kind).map(fixtures.path)
        guard let first = projects.first else { return }
        let launched = try CopySession.launch(
            copy: copy, project: first, shellFolder: fixtures.shellFolder(withAlias: kind != .noAITool),
            extra: kind == .twoWindows ? ToolArguments.newWindowSetting : []
        )
        defer { runner.note("session \(kind.rawValue): " + launched.quit()) }
        try "\(launched.pid)\n".write(to: work.appendingPathComponent("pid"), atomically: true, encoding: .utf8)
        runner.note("session \(kind.rawValue) (\(kind.summary)): pid \(launched.pid)")
        let live = Live(
            session: launched,
            input: GuardedInput(frontGuard: FrontmostGuard(
                copyPID: launched.pid,
                copyBundleID: BundleRename.copyBundleID
            )),
            screens: screens,
            fixtures: fixtures
        )
        guard live.waitShown(first.lastPathComponent, timeout: Timing.launchTimeout) else {
            throw Blocked(description: "session \(kind.rawValue): the first project's window did not show")
        }
        for project in projects.dropFirst() {
            try launched.open(project)
            guard live.waitFor(
                Timing.projectOpenTimeout,
                { (try? live.tile(project.lastPathComponent)) != nil
                    || live.ax.windows
                    .contains { (AXReader.string($0, kAXTitleAttribute) ?? "").contains(project.lastPathComponent)
                    } }
            ) != nil
            else { throw Blocked(description: "session \(kind.rawValue): \(project.lastPathComponent) did not open") }
            // try? above: "no tile yet" is the waiting state
        }
        live.pause(Timing.settle)
        try live.ax.dump().write(
            to: evidence.appendingPathComponent("ax-\(kind.rawValue).txt"),
            atomically: true,
            encoding: .utf8
        )
        checks(live)
    }

    /// The fixture login shells answer as planned: `claude` an alias (S1, S2), absent (S3).
    private func verifyShells(_ fixtures: FixtureMaker) -> Bool {
        let probe = { (alias: Bool) -> Shell.Result in
            Shell.run(
                "/bin/zsh",
                ["-l", "-i", "-c", "command -v claude"],
                environment: ["ZDOTDIR": fixtures.shellFolder(withAlias: alias).path, "HOME": fixtures.home,
                              "TERM": "dumb"],
                timeout: Timing.probeTimeout
            )
        }
        let alias = probe(true)
        let plain = probe(false)
        let ok = alias.output.contains("alias") && plain.status != 0
        runner.note("fixture shells: alias shell → \(alias.output.trimmingCharacters(in: .whitespacesAndNewlines)); "
            + "plain shell exit \(plain.status)" + (ok ? "" : " (NOT as planned: L8 is blocked)"))
        return ok
    }

    private func removeWork() {
        guard PathSafety.mayDelete(work.path) else {
            runner.note("left \(work.path) in place: not a deletable work folder")
            return
        }
        do {
            try FileManager.default.removeItem(at: work)
            runner.note("removed the copy and the fixtures (\(work.path))")
        } catch {
            runner.note("could not remove \(work.path): \(error.localizedDescription)")
        }
    }

    private func finish(reasonIfMissing: String) -> Int32 {
        let outcomes = runner.outcomes(reasonIfMissing: reasonIfMissing)
        let tsv = ([ResultFormat.tsvHeader] + outcomes.flatMap(ResultFormat.tsvLines)).joined(separator: "\n") + "\n"
        let summary = ResultFormat.summary(outcomes, notes: runner.notes, header: header)
        do {
            try tsv.write(to: evidence.appendingPathComponent("results.tsv"), atomically: true, encoding: .utf8)
            try summary.write(to: evidence.appendingPathComponent("summary.md"), atomically: true, encoding: .utf8)
        } catch {
            print("could not write the evidence: \(error.localizedDescription)")
        }
        print(summary)
        return ResultFormat.exitCode(outcomes, stopped: runner.stopped)
    }
}
