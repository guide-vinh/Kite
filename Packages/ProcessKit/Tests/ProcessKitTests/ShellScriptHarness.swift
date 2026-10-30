import CoreKit
import Darwin
import Foundation
import os
import ProcessKit

/// Runs `sh -c <script>` through the real runner. `sh` is resolved on the test process's PATH at runtime.
struct ShellScriptHarness {
    /// Interval between two looks for a file the script writes (`ScriptRun.waitForPID`; no deadline).
    static let pollInterval: Duration = .milliseconds(10)

    let shell: URL
    let childEnvironment: [String: String]
    let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    init?() {
        let hostEnvironment = ProcessInfo.processInfo.environment
        let lookup = ShellEnvironment(shell: nil, variables: hostEnvironment, source: .loginShell)
        guard let shell = PathExecutableLocator().locate("sh", in: lookup), let path = hostEnvironment["PATH"] else {
            return nil
        }
        self.shell = shell
        childEnvironment = ["PATH": path]
    }

    func runner(
        gracePeriod: Duration = ProcessKitTiming.terminationGracePeriod,
        timer: any ProcessTimer = ContinuousProcessTimer()
    ) -> FoundationProcessRunner {
        FoundationProcessRunner(logger: logger, terminationGracePeriod: gracePeriod, timer: timer)
    }

    /// `$1` inside the script is `argument`.
    func run(
        _ script: String,
        argument: String = "",
        runner: FoundationProcessRunner? = nil,
        environment: [String: String]? = nil,
        currentDirectory: URL? = nil,
        timeout: Duration = .seconds(30)
    ) async throws(ProcessError) -> ProcessResult {
        try await (runner ?? self.runner()).run(
            executable: shell,
            arguments: ["-c", script, "sh", argument],
            environment: environment ?? childEnvironment,
            currentDirectory: currentDirectory,
            timeout: timeout
        )
    }

    /// The PID the script wrote to `file`, or `nil` while it has not (yet).
    static func readPID(in file: URL) -> pid_t? {
        // `try?`: the file does not exist until the script writes it.
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        return pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// `true` when no process with `pid` exists any more.
    static func isGone(_ pid: pid_t) -> Bool {
        kill(pid, 0) == -1 && errno == ESRCH
    }
}
