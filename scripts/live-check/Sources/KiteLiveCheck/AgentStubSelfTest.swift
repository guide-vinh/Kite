import Darwin
import Foundation
import LiveCheckCore

/// Runs each stub once in the harness (not in the copy; no input, no network): started with an open, silent stdin, its
/// executable path is read with `proc_pidpath` and must name its agent by Kite's rule (and only that agent); then its
/// quit cue must end it with status 0 within `Timing.stubExitWait`, its output holding the banner and the exit line.
/// Any miss stops the fixture build: a check would otherwise drive a stub the copy does not see as an agent.
@MainActor
struct AgentStubSelfTest {
    let layout: AgentStubLayout
    let console: Console

    func run() async throws {
        for kind in AgentStubKind.allCases {
            try await check(kind)
        }
    }

    private func check(_ kind: AgentStubKind) async throws {
        let name = "selftest-\(kind.program)"
        let process = Process()
        process.executableURL = layout.script(kind)
        process.arguments = ["--name", name]
        let input = Pipe()
        let output = PipeCollector()
        process.standardInput = input
        process.standardOutput = output.pipe
        process.standardError = output.pipe
        try process.run()
        defer {
            if process.isRunning {
                process.terminate()
            }
            // try?: the cue file may not have been written; nothing else is under the control folder for this name.
            try? FileManager.default.removeItem(at: layout.cueFile(name: name))
        }
        try await Waiter.pause(Timing.stubSelfTestSettle)
        let path = Self.executablePath(of: process.processIdentifier)
        guard AgentStubLayout.agents(namedBy: path) == [kind] else {
            throw HarnessError.fixtureFailed("stub \(kind.program) runs as \"\(path)\", which does not name only "
                + "\(kind.program) by the agent rule")
        }
        try Data(AgentStubCue.quit.fileText(sequence: 1).utf8).write(to: layout.cueFile(name: name), options: .atomic)
        let ended = try await Waiter.until(timeout: Timing.stubExitWait) { !process.isRunning }
        guard ended, process.terminationStatus == 0 else {
            throw HarnessError.fixtureFailed("stub \(kind.program) did not end with status 0 on its quit cue")
        }
        try input.fileHandleForWriting.close()
        let text = await output.text()
        guard text.contains(kind.bannerMarker), text.contains(AgentStubScript.exitLine) else {
            throw HarnessError.fixtureFailed("stub \(kind.program) printed neither its banner nor its exit line")
        }
        console.line("stub self-test \(kind.program): runs as \(path) (agent rule: \(kind.program)); quit cue → exit 0")
    }

    /// `proc_pidpath` of `pid`, or "" when unreadable.
    static func executablePath(of pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: Limits.processPathBufferSize)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return "" }
        return String(decoding: buffer.prefix(Int(length)).map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
