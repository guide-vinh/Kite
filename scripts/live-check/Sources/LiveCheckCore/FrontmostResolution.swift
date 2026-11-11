import Foundation

/// Combines the two readings of the frontmost app (Accessibility's focused application and NSWorkspace's frontmost
/// application) into the one id `FocusGuard` evaluates. Strict: when both are available and disagree, the result is
/// whichever is not the copy, so a stale reading can never let an event through.
public enum FrontmostResolution {
    public static func combined(accessibility: String?, workspace: String?, copyBundleID: String) -> String? {
        switch (accessibility, workspace) {
        case let (ax?, ws?):
            if ax == ws {
                return ax
            }
            return ax == copyBundleID ? ws : ax
        case let (ax?, nil):
            return ax
        case let (nil, ws?):
            return ws
        case (nil, nil):
            return nil
        }
    }
}
