#if DEBUG
    import CoreGraphics
    import Foundation

    /// SECONDSCREEN: which screen the harness's copy places its windows on, and where. Debug builds only, the copy only
    /// (`LiveCheckHookPolicy.isCopy`), and only when the harness passes `launchArgument` followed by a Quartz display
    /// id (it does when the person's main screen is not the only one). Pure, so tests pin it.
    enum LiveCheckScreenPolicy {
        /// The launch argument the harness passes to the copy, followed by the target display id.
        static let launchArgument = "-KiteLiveCheckScreen"

        /// SPARKLEINSTALL: the display id in the environment when the copy was launched without arguments (Sparkle's
        /// relaunch through Launch Services; the harness writes it into the copy's `LSEnvironment`).
        static let environmentVariable = "KITE_LIVE_CHECK_DISPLAY"

        /// The target display id: the argument's, else the environment's; `nil` when this launch places nothing.
        static func displayID(bundleID: String, arguments: [String], environment: [String: String] = [:]) -> UInt32? {
            guard LiveCheckHookPolicy.isCopy(bundleID: bundleID) else {
                return nil
            }
            guard let index = arguments.firstIndex(of: launchArgument), index + 1 < arguments.count else {
                return environment[environmentVariable].flatMap { UInt32($0) }
            }
            return UInt32(arguments[index + 1])
        }

        /// `frame` moved to the centre of `visibleFrame` (Cocoa coordinates), its size kept but no larger than the
        /// visible frame.
        static func centred(_ frame: CGRect, in visibleFrame: CGRect) -> CGRect {
            let width = min(frame.width, visibleFrame.width)
            let height = min(frame.height, visibleFrame.height)
            return CGRect(
                x: (visibleFrame.midX - width / 2).rounded(), y: (visibleFrame.midY - height / 2).rounded(),
                width: width, height: height
            )
        }

        /// Whether a window must be (re)placed: a window seen for the first time unless it already lies wholly on the
        /// target screen (a window torn off there stays where it was dropped); a known one once its centre left the
        /// target screen (a check's own move or resize on that screen is left alone).
        static func needsPlacement(_ frame: CGRect, isNew: Bool, screenFrame: CGRect) -> Bool {
            if isNew {
                return !screenFrame.contains(frame)
            }
            return !screenFrame.contains(CGPoint(x: frame.midX, y: frame.midY))
        }
    }
#endif
