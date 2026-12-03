import Foundation

/// Decides, before every screenshot, whether the copy's window may be captured (brief HARNESS3 item 1). A window
/// captured by its id while another app is in front can still be captured, but it can show stale content: the Kite
/// terminal does not draw while it is covered (ADR 2026-11-30-kite-engine-is-the-default, a shot taken while another
/// app was frontmost showed an empty grid). So a shot is taken only when the combined frontmost reading
/// (`FrontmostResolution`, strict) is the copy and the window is on screen; otherwise it is skipped with a reason.
/// Never the full screen, never another app's window. Background mode (LIVEFREE, `isBackground`): the copy is never
/// frontmost there, so only "on screen" is required, and the shot carries `WindowCoverage.coveredNote` when the window
/// was fully covered (the terminal grid may then be blank; SwiftUI content is current).
public enum CaptureGuard {
    public static let skippedPrefix = "screenshot skipped"

    public static func decide(
        frontmostBundleID: String?,
        copyBundleID: String,
        windowIsOnScreen: Bool,
        isBackground: Bool = false
    ) -> CaptureDecision {
        if isBackground {
            return windowIsOnScreen ? .capture : .skip("\(skippedPrefix): the copy's window is not on screen")
        }
        guard let frontmostBundleID, frontmostBundleID == copyBundleID else {
            let found = frontmostBundleID ?? "no frontmost app"
            return .skip("\(skippedPrefix): frontmost is \(found), not the copy")
        }
        guard windowIsOnScreen else {
            return .skip("\(skippedPrefix): the copy's window is not on screen")
        }
        return .capture
    }
}
