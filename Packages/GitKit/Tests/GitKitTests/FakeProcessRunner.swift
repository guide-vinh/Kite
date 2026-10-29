import CoreKit
import Foundation

/// Records calls and returns scripted outcomes in order (one per call).
actor FakeProcessRunner: ProcessRunner {
    struct Call: Equatable {
        let executable: URL
        let arguments: [String]
        let environment: [String: String]
        let currentDirectory: URL?
        let standardInput: Data?
        let timeout: Duration
    }

    private var outcomes: [Result<ProcessResult, ProcessError>]
    private(set) var calls: [Call] = []

    init(outcomes: [Result<ProcessResult, ProcessError>]) {
        self.outcomes = outcomes
    }

    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult {
        calls.append(Call(
            executable: executable, arguments: arguments, environment: environment,
            currentDirectory: currentDirectory, standardInput: standardInput, timeout: timeout
        ))
        guard !outcomes.isEmpty else {
            throw .launchFailed(executable: executable, reason: "no scripted outcome left")
        }
        return try outcomes.removeFirst().get()
    }
}
