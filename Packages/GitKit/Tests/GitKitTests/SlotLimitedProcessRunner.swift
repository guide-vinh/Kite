import CoreKit
import Foundation
import ProcessKit

/// The tests' `ProcessRunner`: a `FoundationProcessRunner` that starts a process only once it holds one of the shared
/// `slots`. Swift Testing runs every GitKit test at once, about 2,200 git processes in all; launched together on a
/// throttled machine (the gate runner) each call's wall time became the length of that queue, and a one-path
/// `check-ignore` hit its 30 s timeout (SMALLFIX). With a slot taken first, a call's timeout measures its own process.
struct SlotLimitedProcessRunner: ProcessRunner {
    let base: FoundationProcessRunner
    let slots: ProcessSlots

    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult {
        try await run(
            executable: executable, arguments: arguments, environment: environment,
            currentDirectory: currentDirectory, standardInput: standardInput, timeout: timeout, outputLimit: nil
        )
    }

    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration,
        outputLimit: Int?
    ) async throws(ProcessError) -> ProcessResult {
        await slots.acquire()
        do throws(ProcessError) {
            let result = try await base.run(
                executable: executable, arguments: arguments, environment: environment,
                currentDirectory: currentDirectory, standardInput: standardInput, timeout: timeout,
                outputLimit: outputLimit
            )
            await slots.release()
            return result
        } catch {
            await slots.release()
            throw error
        }
    }
}
