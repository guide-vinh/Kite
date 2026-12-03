#if DEBUG
import Foundation

/// When the live-check hook (`LiveCheckHook`, LIVEFREE) starts: Debug builds only, the launch argument present, and
/// the app being the harness's renamed copy (its bundle id ends with `copySuffix`, as `kite-live-check prepare` names
/// it). Pure, so tests pin it.
enum LiveCheckHookPolicy {
    /// The launch argument the harness passes to the copy.
    static let launchArgument = "-KiteLiveCheckHook"
    /// The end of the copy's bundle id (`<Kite's id>.agentcheck`).
    static let copySuffix = ".agentcheck"

    static func isCopy(bundleID: String) -> Bool {
        bundleID.hasSuffix(copySuffix)
    }

    static func isEnabled(bundleID: String, arguments: [String]) -> Bool {
        isCopy(bundleID: bundleID) && arguments.contains(launchArgument)
    }
}
#endif
