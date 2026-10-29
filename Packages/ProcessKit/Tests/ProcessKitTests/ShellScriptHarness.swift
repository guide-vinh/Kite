import CoreKit
import Darwin
import Foundation
import os
import ProcessKit

/// Runs `sh -c <script>` through the real runner. `sh` is resolved on the test process's PATH at runtime.
struct ShellScriptHarness {
    static let pollInterval: Duration = .milliseconds(10)
    static let pollLimit: Duration = .seconds(5)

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

    func runner(gracePeriod: Duration = ProcessKitTiming.terminationGracePeriod) -> FoundationProcessRunner {
        FoundationProcessRunner(logger: logger, terminationGracePeriod: gracePeriod)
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

    /// Waits until the script has written its PID to `file`.
    static func waitForPID(in file: URL) async throws -> pid_t? {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: pollLimit)
        while clock.now < deadline {
            if let text = try? String(contentsOf: file, encoding: .utf8), // `try?`: file may not exist yet.
               let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines))
            {
                return pid
            }
            try await Task.sleep(for: pollInterval)
        }
        return nil
    }

    /// `true` when no process with `pid` exists any more.
    static func isGone(_ pid: pid_t) -> Bool {
        kill(pid, 0) == -1 && errno == ESRCH
    }
}
