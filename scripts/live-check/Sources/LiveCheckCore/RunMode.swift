import Foundation

/// How `run` treats the user's focus (brief LC4, `--mode`).
/// - `focusSafe` (the default): the harness never activates anything. The copy is launched and relaunched without
///   activating it. Read-only checks (`CheckInputNeed.readOnly`) run in the background; a check that needs input
///   starts only while the copy is frontmost (read fresh each time) and is otherwise QUEUED, "waiting for focus", and
///   tried again whenever the person brings the copy to the front. A locked screen pauses every check.
/// - `classic`: LC1/LC2's behaviour: the launch activates the copy and a bounded number of re-activations
///   (`FocusRegainer`) bring it back before a check.
public enum RunMode: String, Sendable, CaseIterable {
    case focusSafe = "focus-safe"
    case classic

    public static let option = "--mode"

    /// Launches and relaunches activate the copy only in `classic`.
    public var activatesCopy: Bool {
        self == .classic
    }

    public static func parse(_ text: String) throws -> RunMode {
        guard let mode = RunMode(rawValue: text) else { throw UsageError.badMode(text) }
        return mode
    }
}
