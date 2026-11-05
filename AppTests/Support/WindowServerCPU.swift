import Foundation

/// CPU seconds used so far by the window server (`ps -o cputime=`), so a frame-time run can report how much
/// compositing work it caused (vibrancy and shadows are composited there, not in the app). Other apps add to it too, so
/// it is evidence for a quiet machine only. Opt-in performance tests only.
enum WindowServerCPU {
    private static let pgrep = URL(filePath: "/usr/bin/pgrep")
    private static let ps = URL(filePath: "/bin/ps")
    private static let secondsPerUnit = 60.0

    /// The window server's CPU time in seconds, or `nil` if it cannot be read.
    static func seconds() -> Double? {
        guard let pid = output(pgrep, ["-x", "WindowServer"])?.split(separator: "\n").first,
              let time = output(ps, ["-o", "cputime=", "-p", String(pid)])
        else {
            return nil
        }
        // [[dd-]hh:]mm:ss.cc
        return time.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ":")
            .reduce(0.0) { total, part in total * secondsPerUnit + (Double(part) ?? 0) }
    }

    private static func output(_ executable: URL, _ arguments: [String]) -> String? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(data: data, encoding: .utf8)
    }
}
