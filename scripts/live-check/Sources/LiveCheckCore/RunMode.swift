import Foundation

/// How `run` treats the user's focus (brief LC4, `--mode`).
/// - `focusSafe` (the default): the harness never activates anything. The copy is launched and relaunched without
///   activating it. Read-only checks (`CheckInputNeed.readOnly`) run in the background; a check that needs input
///   starts only while the copy is frontmost (read fresh each time) and is otherwise QUEUED, "waiting for focus", and
///   tried again whenever the person brings the copy to the front. A locked screen pauses every check.
/// - `background` (LIVEFREE): the person keeps using the Mac. Nothing is activated and no event goes through the
///   window server: Accessibility actions on the copy's own elements run while another app is frontmost, and keys and
///   typing go to the copy's Debug-only command channel (`-KiteLiveCheckHook`, `CopyHook`) as events made inside
///   the copy. A step that needs the pointer or another real event is refused ("needs idle", `BackgroundInput`)
///   and the check is NOT RUN with that reason. The run counts every time the copy became frontmost right after one
///   of its own steps (it should stay 0).
/// - `classic`: LC1/LC2's behaviour: the launch activates the copy and a bounded number of re-activations
///   (`FocusRegainer`) bring it back before a check.
public enum RunMode: String, Sendable, CaseIterable {
    case focusSafe = "focus-safe"
    case classic
    case background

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
