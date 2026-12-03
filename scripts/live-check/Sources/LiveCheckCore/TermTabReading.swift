import Foundation

/// The commands the TERMTAB checks type and what they read back from the Kite terminal's AX text. Pure.
public enum TermTabReading {
    /// Prints the shell's own PID as `TTPID-<pid>`; the typed line itself shows `TTPID-%s`, which never parses.
    public static var pidCommand: String {
        "printf '\(TermTabLabels.pidPrefix)%s\\n' $$"
    }

    /// Prints `count` numbered lines `TTB-0001…`, pausing `pause` seconds (the `sleep` argument) after each: output
    /// that keeps arriving while the tab moves.
    public static func loopCommand(count: Int, pause: String) -> String {
        "for i in $(seq 1 \(count)); do printf '\(TermTabLabels.loopPrefix)%04d\\n' \"$i\"; sleep \(pause); done"
    }

    /// The PIDs printed by `pidCommand` in `text`, in order.
    public static func pids(in text: String) -> [Int32] {
        text.components(separatedBy: "\n").compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(TermTabLabels.pidPrefix) else { return nil }
            let digits = trimmed.dropFirst(TermTabLabels.pidPrefix.count)
            guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            return Int32(digits)
        }
    }
}
