import CoreKit
import Foundation
import os

/// `ProcessRunner` on top of Foundation's `Process`. Never blocks the calling thread:
/// exit is observed through `terminationHandler`, pipes are drained on GCD threads.
/// `timeout` and task cancellation bound the whole call, including draining the pipes after exit.
public struct FoundationProcessRunner: ProcessRunner {
    private let logger: Logger
    private let terminationGracePeriod: Duration
    private let timer: any ProcessTimer

    /// - Parameter timer: what the timeout and the grace period wait on (real time unless a test injects its own).
    public init(
        logger: Logger,
        terminationGracePeriod: Duration = ProcessKitTiming.terminationGracePeriod,
        timer: any ProcessTimer = ContinuousProcessTimer()
    ) {
        self.logger = logger
        self.terminationGracePeriod = terminationGracePeriod
        self.timer = timer
    }

    public func run(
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

    /// Reaching `outputLimit` stops the stdout drain, which closes the read end and stops the process the way a
    /// timeout does (`stop`: SIGTERM, then SIGKILL after the grace period); the run then ends normally with the bytes
    /// read so far and `isOutputTruncated`.
    public func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration,
        outputLimit: Int?
    ) async throws(ProcessError) -> ProcessResult {
        let deadline = ContinuousClock.now.advanced(by: timeout)
        guard !Task.isCancelled else { throw .cancelled(executable: executable) }
        let process = Self.makeProcess(executable, arguments, environment, currentDirectory)
        let feeder = try makeFeeder(for: standardInput, executable: executable)
        process.standardInput = feeder?.pipe ?? FileHandle.nullDevice
        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe
        let monitor = ProcessExitMonitor(timer: timer)
        process.terminationHandler = { finished in
            monitor.recordExit(Self.exitStatus(of: finished))
        }
        try launch(process, executable: executable)
        // The stdin write is bounded by this call: however it ends, a pending write is abandoned.
        defer { feeder?.stop() }
        if let feeder, let standardInput {
            feeder.start(writing: standardInput)
        }
        let output = PipeDrain.start(outputPipe.fileHandleForReading, limit: outputLimit, logger: logger) {
            Task { await stop(process, monitor: monitor) }
        }
        let errors = PipeDrain.start(errorPipe.fileHandleForReading, logger: logger)
        let status = try await awaitExit(process, executable: executable, monitor: monitor, deadline: deadline, timeout)
        return try await awaitOutput(status, executable: executable, output: output, errors: errors, deadline, timeout)
    }

    private static func makeProcess(
        _ executable: URL,
        _ arguments: [String],
        _ environment: [String: String],
        _ currentDirectory: URL?
    ) -> Process {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = currentDirectory
        return process
    }

    /// `nil` input needs no feeder: the child's stdin is the null device.
    private func makeFeeder(for input: Data?, executable: URL) throws(ProcessError) -> StandardInputFeeder? {
        guard input != nil else { return nil }
        return try StandardInputFeeder(executable: executable, logger: logger)
    }

    private func launch(_ process: Process, executable: URL) throws(ProcessError) {
        do {
            try process.run()
        } catch {
            logger.error("Launch failed for \(executable.lastPathComponent, privacy: .public)")
            throw .launchFailed(executable: executable, reason: error.localizedDescription)
        }
    }

    private func awaitExit(
        _ process: Process,
        executable: URL,
        monitor: ProcessExitMonitor,
        deadline: ContinuousClock.Instant,
        _ timeout: Duration
    ) async throws(ProcessError) -> ProcessExitStatus {
        switch await monitor.wait(timeout: Self.remaining(until: deadline), honoringCancellation: true) {
        case let .exited(status):
            status
        case .timedOut:
            logger.warning("Timed out: \(executable.lastPathComponent, privacy: .public)")
            await stop(process, monitor: monitor)
            throw .timedOut(executable: executable, timeout: timeout)
        case .cancelled:
            await stop(process, monitor: monitor)
            throw .cancelled(executable: executable)
        }
    }

    /// Waits for both pipes to reach EOF within the time left before `deadline`, honouring cancellation.
    /// A grandchild that inherited a pipe can hold it open after the child exited; then the drains are
    /// abandoned (they finish when that grandchild closes the pipe) and the call fails.
    private func awaitOutput(
        _ status: ProcessExitStatus,
        executable: URL,
        output: AsyncOneShot<PipeOutput>,
        errors: AsyncOneShot<PipeOutput>,
        _ deadline: ContinuousClock.Instant,
        _ timeout: Duration
    ) async throws(ProcessError) -> ProcessResult {
        // Reuses the exit monitor as a one-shot "both pipes drained" signal carrying the exit status.
        let drained = ProcessExitMonitor(timer: timer)
        Task {
            _ = await output.value()
            _ = await errors.value()
            drained.recordExit(status)
        }
        switch await drained.wait(timeout: Self.remaining(until: deadline), honoringCancellation: true) {
        case .exited:
            let standardOutput = await output.value()
            return await ProcessResult(
                status: status, standardOutput: standardOutput.data, standardError: errors.value().data,
                isOutputTruncated: standardOutput.reachedLimit
            )
        case .timedOut:
            logger.warning("Timed out draining output: \(executable.lastPathComponent, privacy: .public)")
            throw .timedOut(executable: executable, timeout: timeout)
        case .cancelled:
            throw .cancelled(executable: executable)
        }
    }

    private static func remaining(until deadline: ContinuousClock.Instant) -> Duration {
        max(.zero, ContinuousClock.now.duration(to: deadline))
    }

    /// SIGTERM, then SIGKILL if the process is still running after the grace period.
    /// Returns once the process has exited; does not wait for pipe EOF.
    private func stop(_ process: Process, monitor: ProcessExitMonitor) async {
        guard !monitor.hasExited else { return }
        process.terminate()
        let graceOutcome = await monitor.wait(timeout: terminationGracePeriod, honoringCancellation: false)
        if case .exited = graceOutcome {
            return
        }
        if process.isRunning {
            logger.warning("Process ignored SIGTERM; sending SIGKILL")
            kill(process.processIdentifier, SIGKILL)
        }
        _ = await monitor.wait(timeout: nil, honoringCancellation: false)
    }

    private static func exitStatus(of process: Process) -> ProcessExitStatus {
        switch process.terminationReason {
        case .uncaughtSignal: .signaled(process.terminationStatus)
        case .exit: .exited(process.terminationStatus)
        @unknown default: .exited(process.terminationStatus)
        }
    }
}
