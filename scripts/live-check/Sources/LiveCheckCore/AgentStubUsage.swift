import Foundation

/// The account usage a stub reports for a cue, and the script lines that report it (USAGE). The status line command
/// comes from the `--settings` file Kite put on the stub's line; without one the stub says so.
public enum AgentStubUsage {
    /// Printed before what the status line showed.
    public static let shownMark = "[stub status line]"
    /// Printed when Kite gave the stub no settings file.
    public static let noSettingsLine = "[stub has no settings file]"
    /// What the stub answers to `--version`: new enough for Kite's status line recorder.
    public static let version = "2.1.332 (Claude Code stub)"
    public static let shortWindowSeconds = 45
    private static let fiveHourSeconds = 2 * 60 * 60
    private static let weekSeconds = 3 * 24 * 60 * 60

    /// The 5-hour and weekly percentages of `cue`, and the seconds to the 5-hour reset; `nil` for another cue.
    public static func report(_ cue: AgentStubCue) -> (fiveHours: Int, week: Int, resetsIn: Int)? {
        switch cue {
        case .usage: (62, 38, fiveHourSeconds)
        case .usageNear: (91, 57, fiveHourSeconds)
        case .usageWeek: (34, 92, fiveHourSeconds)
        case .usageReset: (77, 39, shortWindowSeconds)
        case .busy, .idle, .wait, .quit, .echo, .paste: nil
        }
    }

    /// The `report <5 hours> <week> <seconds>` function.
    static let function = [
        "report() {",
        "  if [ -z \"$settings\" ]; then printf '%s\\n' '\(noSettingsLine)'; return; fi",
        "  line=$(plutil -extract statusLine.command raw -o - \"$settings\")",
        "  now=$(date +%s)",
        "  json=\"{\\\"workspace\\\":{\\\"project_dir\\\":\\\"$PWD\\\"},\\\"rate_limits\\\":{\\\"five_hour\\\":\"",
        "  json=\"$json{\\\"used_percentage\\\":$1,\\\"resets_at\\\":$((now + $3))},\\\"seven_day\\\":\"",
        "  json=\"$json{\\\"used_percentage\\\":$2,\\\"resets_at\\\":$((now + \(weekSeconds)))}}}\"",
        "  shown=$(printf '%s' \"$json\" | /bin/sh -c \"$line\")",
        "  printf '%s %s\\n' '\(shownMark)' \"$shown\"",
        "}",
    ]

    /// The loop's `case` lines.
    static var cueLines: [String] {
        AgentStubCue.allCases.compactMap { cue in
            report(cue).map { "        \(cue.rawValue)) report \($0.fiveHours) \($0.week) \($0.resetsIn) ;;" }
        }
    }
}
