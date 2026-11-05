/// The mark before a terminal pill's title (Floating Glass spec §7 "Claude session" / "Running job", §9 terminal pill;
/// round 3 item 5): the `stop.circle` once the shell ended; the 11 pt `sparkle` in `ClaudeBadge` while Claude Code is
/// the foreground job; the 7 pt `RunningIndicator` dot while the shell runs anything else; nothing before it started.
/// The sparkle keeps `ClaudeBadge` on the selected chip too, as the rail's row glyph does (the white sparkle belongs
/// to the rail's filled disc only); `Claude badge on chip (ChipFill)` and `… on terminal panel` are guarded at 3:1.
/// Pure (`TerminalPillMarkTests`).
enum TerminalPillMark: Sendable, Equatable {
    case none
    case running
    case claude
    case exited

    /// Exited wins over Claude (a stale probe of a closed shell), Claude over running.
    static func resolve(hasExited: Bool, isRunning: Bool, isClaude: Bool) -> TerminalPillMark {
        if hasExited {
            return .exited
        }
        guard isRunning else {
            return .none
        }
        return isClaude ? .claude : .running
    }
}
