import Foundation

/// Writes the harness's output: standard output, standard error, and (during a run) a log file. Never `print`.
@MainActor
final class Console {
    private var logHandle: FileHandle?

    init() {}

    func attachLog(_ url: URL) throws {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        logHandle = try FileHandle(forWritingTo: url)
    }

    func line(_ text: String) {
        write(text, to: .standardOutput)
    }

    func error(_ text: String) {
        write(text, to: .standardError)
    }

    func step(_ text: String) {
        line("==> \(text)")
    }

    private func write(_ text: String, to handle: FileHandle) {
        let data = Data((text + "\n").utf8)
        handle.write(data)
        logHandle?.write(data)
    }
}
