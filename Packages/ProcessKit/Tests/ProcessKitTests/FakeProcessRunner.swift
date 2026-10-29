import CoreKit
import Foundation

/// Records calls and returns a canned outcome.
actor FakeProcessRunner: ProcessRunner {
    struct Call: Equatable {
        let executable: URL
        let arguments: [String]
        let environment: [String: String]
        let currentDirectory: URL?
        let timeout: Duration
    }

    private let outcome: Result<ProcessResult, ProcessError>
    private(set) var calls: [Call] = []

    init(outcome: Result<ProcessResult, ProcessError>) {
        self.outcome = outcome
    }

    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult {
        calls.append(Call(
            executable: executable, arguments: arguments, environment: environment,
            currentDirectory: currentDirectory, timeout: timeout
        ))
        return try outcome.get()
    }
}
