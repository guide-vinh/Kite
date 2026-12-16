import Foundation
import LiveCheckCore

/// Starting, cueing and ending the AI tool stubs (`AgentStubBuilder`) in the copy's shown terminal tab. A stub starts
/// only from a line that `AgentStubCommand.startsOnlyAStub` accepts (its absolute path; never a bare `claude`), and is
/// seen in `ps` under the copy by its interpreter, script and `--name`. Cues go through the stub's cue file (no input
/// event). Every event still goes through `InputGate` (via `TerminalDriver.type`).
@MainActor
struct L2StubDriver {
    let context: CheckContext
    let terminal: TerminalDriver

    var layout: AgentStubLayout {
        AgentStubLayout(paths: context.paths)
    }

    /// Types the export and start line into the shown tab and waits for the stub's process.
    func start(_ kind: AgentStubKind, name: String, extra: [String] = []) async throws {
        guard FileManager.default.isExecutableFile(atPath: layout.script(kind).path) else {
            throw V1CheckError.notFound("the \(kind.program) stub at \(layout.script(kind).path) (fixtures not built?)")
        }
        guard let line = AgentStubCommand.exportAndStart(kind, name: name, layout: layout, extra: extra),
              AgentStubCommand.startsOnlyAStub(line, layout: layout)
        else { throw HarnessError.safetyRefusal("the \(kind.program) stub line for \(name) is not a stub-only line") }
        let staleCue = layout.cueFile(name: name)
        if FileManager.default.fileExists(atPath: staleCue.path) {
            try FileManager.default.removeItem(at: staleCue) // An earlier quit cue would end the new stub at once.
        }
        try await terminal.type(line)
        guard try await waitFor(kind, name: name, running: true) else {
            throw V1CheckError.timedOut("the \(kind.program) stub \(name) running under the copy")
        }
        context.log("stub \(kind.program) \(name) runs (started by its path, PATH extended in the tab)")
    }

    func isRunning(_ kind: AgentStubKind, name: String) async throws -> Bool {
        try await terminal.workspace.processTree().descendants(of: context.pid).contains {
            AgentStubCommand.isStubRow($0.arguments, kind: kind, name: name, layout: layout)
        }
    }

    func waitFor(_ kind: AgentStubKind, name: String, running: Bool) async throws -> Bool {
        try await Waiter.until(timeout: running ? Timing.stubStartWait : Timing.stubExitWait) {
            try await isRunning(kind, name: name) == running
        }
    }

    /// Whether any stub runs under the copy.
    func anyRunning() async throws -> Bool {
        try await terminal.workspace.processTree().descendants(of: context.pid).contains {
            AgentStubCommand.isAnyStubRow($0.arguments, layout: layout)
        }
    }

    /// Writes `cue` for the stub `name` (it acts within a second). The sequence is the time in milliseconds, so a cue
    /// repeated later is a new one.
    func cue(_ cue: AgentStubCue, _ name: String) throws {
        let sequence = Int(Date().timeIntervalSince1970 * Double(Self.millisecondsPerSecond))
        try Data(cue.fileText(sequence: sequence).utf8).write(to: layout.cueFile(name: name), options: .atomic)
        context.log("cue \(cue.rawValue) → stub \(name)")
    }

    /// Cleanup: the quit cue to each stub, then waits until none runs under the copy. Logs, never throws.
    func quitAll(_ sessions: [(AgentStubKind, String)]) async {
        do {
            for (_, name) in sessions {
                try cue(.quit, name)
            }
            let gone = try await Waiter.until(timeout: Timing.stubExitWait) { try await !anyRunning() }
            context.log(gone ? "stubs ended" : "a stub still runs after its quit cue (closing the projects ends it)")
        } catch {
            context.log("cleanup stubs: \(error.localizedDescription)")
        }
    }

    private static let millisecondsPerSecond = 1000
}
