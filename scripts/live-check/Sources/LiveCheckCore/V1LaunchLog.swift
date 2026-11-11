import Foundation

/// The copy's own launch measurement (`LaunchTimer`: "Launch: first window after <ms> ms", process start to the first
/// window's content) read from `log show` output, and the `log show` arguments for the copy's subsystem only.
public enum V1LaunchLog {
    static let marker = "Launch: first window after "

    /// Every value logged, in output order.
    public static func milliseconds(in output: String) -> [Int] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            guard let range = line.range(of: marker) else { return nil }
            let digits = line[range.upperBound...].prefix(while: \.isNumber)
            return Int(digits)
        }
    }

    /// `log show` for the copy's subsystem over the last `seconds`, message text only.
    public static func arguments(subsystem: String, lastSeconds seconds: Int) -> [String] {
        ["show", "--last", "\(seconds)s", "--style", "compact", "--predicate", "subsystem == \"\(subsystem)\""]
    }
}
