import Foundation

/// Parses `ps -axo pid=,comm=` output (one process per line: PID, spaces, executable path; the path may contain
/// spaces) into processes without a bundle id (the caller adds it). Lines that do not start with a PID are skipped.
public enum ProcessListParser {
    public static func parse(_ output: String) -> [RunningProcess] {
        output.split(whereSeparator: \.isNewline).compactMap(process)
    }

    private static func process(_ line: Substring) -> RunningProcess? {
        let trimmed = line.drop(while: { $0 == " " })
        let digits = trimmed.prefix(while: \.isNumber)
        guard !digits.isEmpty, let pid = Int32(digits) else { return nil }
        let path = trimmed.dropFirst(digits.count).drop(while: { $0 == " " })
        guard !path.isEmpty else { return nil }
        return RunningProcess(pid: pid, executablePath: String(path), bundleID: nil)
    }
}
