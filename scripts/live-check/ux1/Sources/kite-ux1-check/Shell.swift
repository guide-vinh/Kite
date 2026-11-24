import Foundation
import UX1CheckCore

/// Runs a helper process (git for fixtures, ditto, PlistBuddy, codesign, defaults delete, screencapture) and waits,
/// pumping the run loop, with a timeout. The tool is a command-line program: waiting here blocks nothing of the app.
enum Shell {
    struct Result {
        let status: Int32
        let output: String
    }

    @discardableResult
    static func run(
        _ executable: String, _ arguments: [String], environment: [String: String]? = nil, directory: String? = nil,
        timeout: Double = Timing.processTimeout
    ) -> Result {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let environment {
            process.environment = environment
        }
        if let directory {
            process.currentDirectoryURL = URL(fileURLWithPath: directory)
        }
        let pipe = Pipe()
        let buffer = OutputBuffer()
        process.standardOutput = pipe
        process.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { handle in buffer.append(handle.availableData) }
        do {
            try process.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            return Result(status: -1, output: "could not run \(executable): \(error.localizedDescription)")
        }
        let deadline = Date() + timeout
        while process.isRunning, Date() < deadline {
            RunLoop.current.run(until: Date() + Timing.pollInterval * 5)
        }
        if process.isRunning {
            process.terminate()
            pipe.fileHandleForReading.readabilityHandler = nil
            return Result(status: -2, output: "timed out after \(timeout) s: \(executable)")
        }
        process.waitUntilExit() // already ended: returns at once, makes terminationStatus valid
        pipe.fileHandleForReading.readabilityHandler = nil
        buffer.append(pipe.fileHandleForReading.readDataToEndOfFile())
        return Result(status: process.terminationStatus, output: buffer.text)
    }

    static func git(_ repo: String, _ arguments: [String], home: String) -> Result {
        run("/usr/bin/git", ["-C", repo] + arguments, environment: FixturePlan.gitEnvironment(home: home))
    }
}

/// Collects a helper's output from the pipe's background handler.
final class OutputBuffer: @unchecked Sendable {
    // @unchecked: every access goes through `lock`.
    private let lock = NSLock()
    private var data = Data()

    func append(_ chunk: Data) {
        lock.lock()
        data.append(chunk)
        lock.unlock()
    }

    var text: String {
        lock.lock()
        defer { lock.unlock() }
        return String(decoding: data, as: UTF8.self)
    }
}
