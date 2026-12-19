import Foundation

extension AppEnvironment {
    /// The pasteboard the editor's and the terminal's Copy and Paste use: `nil` (the general pasteboard), except in a
    /// Debug build running as the live-check harness's renamed copy, which keeps its own named pasteboard
    /// (`LiveCheckHookPolicy.clipboardName`) so a live check never reads or replaces the person's clipboard.
    static func clipboardName(bundle: Bundle) -> String? {
        #if DEBUG
            bundle.bundleIdentifier.flatMap(LiveCheckHookPolicy.clipboardName(bundleID:))
        #else
            nil
        #endif
    }
}
