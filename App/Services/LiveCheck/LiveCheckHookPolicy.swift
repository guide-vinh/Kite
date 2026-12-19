#if DEBUG
    import Foundation

    /// When the live-check hook (`LiveCheckHook`, LIVEFREE) starts: Debug builds only, the launch argument present, and
    /// the app being the harness's renamed copy (its bundle id ends with `copySuffix`, as `kite-live-check prepare`
    /// names it). Pure, so tests pin it.
    enum LiveCheckHookPolicy {
        /// The launch argument the harness passes to the copy.
        static let launchArgument = "-KiteLiveCheckHook"
        /// The end of the copy's bundle id (`<Kite's id>.agentcheck`).
        static let copySuffix = ".agentcheck"

        static func isCopy(bundleID: String) -> Bool {
            bundleID.hasSuffix(copySuffix)
        }

        /// IDLEWIN: the named pasteboard of the copy's editor and terminal Copy and Paste (every launch of the copy,
        /// any mode), so a live check never touches the person's clipboard; `nil` outside the copy.
        static func clipboardName(bundleID: String) -> String? {
            isCopy(bundleID: bundleID) ? bundleID + clipboardSuffix : nil
        }

        static let clipboardSuffix = ".clipboard"

        static func isEnabled(bundleID: String, arguments: [String]) -> Bool {
            isCopy(bundleID: bundleID) && arguments.contains(launchArgument)
        }

        /// The argument the harness adds in background mode, where the person keeps using the Mac.
        static let backgroundArgument = "-KiteLiveCheckBackground"

        /// BOARDCLICK: the copy launched for a background run never makes itself the active app (`AppActivator`): a row
        /// opened there (the A8 timing) would take the person's focus.
        static func isBackgroundCopy(bundleID: String, arguments: [String]) -> Bool {
            isCopy(bundleID: bundleID) && arguments.contains(backgroundArgument)
        }
    }
#endif
