import CoreKit
import Foundation
@testable import ProcessKit

/// A stand-in for the login shell: answers the capture command with exactly the environment it was started with
/// (`marker` + `env -0` form), as a shell whose startup files add nothing would. Records the received environments.
actor EchoEnvironmentProcessRunner: ProcessRunner {
    private(set) var receivedEnvironments: [[String: String]] = []

    func run(
        executable _: URL,
        arguments _: [String],
        environment: [String: String],
        currentDirectory _: URL?,
        standardInput _: Data?,
        timeout _: Duration
    ) async throws(ProcessError) -> ProcessResult {
        receivedEnvironments.append(environment)
        let entries = environment.map { $0.key + "=" + $0.value + "\0" }.joined()
        let output = LoginShellEnvironmentProvider.environmentMarker + entries
        return ProcessResult(status: .exited(0), standardOutput: Data(output.utf8), standardError: Data())
    }
}
