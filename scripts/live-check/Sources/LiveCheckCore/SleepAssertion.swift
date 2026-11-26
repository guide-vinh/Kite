import Foundation

/// The `caffeinate` call of a live run (brief LC2-p5 item 4): display (`d`), idle (`i`), disk (`m`) and system (`s`)
/// sleep held off and user activity declared (`u`), for as long as the harness process lives (`-w <pid>`).
public enum SleepAssertion {
    public static let tool = "caffeinate"
    public static let flags = "-dimsu"

    public static func arguments(harnessPID: Int32) -> [String] {
        [flags, "-w", String(harnessPID)]
    }
}
