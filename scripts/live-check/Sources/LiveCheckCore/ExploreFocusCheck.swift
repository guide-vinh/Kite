import Foundation

/// `explore` launches the copy hidden and without activating it. This decides whether that held: `nil` = the user's
/// focus is untouched; otherwise the reason the copy must be quit at once (exit 2).
public enum ExploreFocusCheck {
    public static let stopAdvice = "explore: the copy took focus; do not run explore again"

    public static func problem(
        frontmostBefore: String?,
        frontmostNow: String?,
        copyIsActive: Bool,
        copyIsHidden: Bool,
        copyOnScreenWindows: Int,
        copyBundleID: String
    ) -> String? {
        if let problem = focusProblem(
            frontmostBefore: frontmostBefore, frontmostNow: frontmostNow, copyIsActive: copyIsActive,
            copyBundleID: copyBundleID
        ) {
            return problem
        }
        if !copyIsHidden || copyOnScreenWindows > 0 {
            return "the copy is visible (hidden: \(copyIsHidden), on-screen windows: \(copyOnScreenWindows))"
        }
        return nil
    }

    /// The focus part alone, for a launch whose windows may show but must not take focus (`ax-smoke`, LC8).
    public static func focusProblem(
        frontmostBefore: String?,
        frontmostNow: String?,
        copyIsActive: Bool,
        copyBundleID: String
    ) -> String? {
        if copyIsActive || frontmostNow == copyBundleID {
            return "the copy became active"
        }
        if frontmostNow != frontmostBefore {
            return "frontmost changed from \(frontmostBefore ?? "none") to \(frontmostNow ?? "none")"
        }
        return nil
    }
}
