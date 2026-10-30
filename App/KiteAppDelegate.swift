import AppKit

/// The app delegate SwiftUI creates (`NSApplicationDelegateAdaptor`): asks before quitting with unsaved changes, and
/// keeps the hidden ⌘= View > Bigger item in the main menu (`CodeFontBiggerAlias`). `KiteApp` hands it the
/// termination guard and the alias of its composition root once a window appears.
@MainActor
final class KiteAppDelegate: NSObject, NSApplicationDelegate {
    /// `nil` until the first window started; without it nothing can be dirty, so the app quits at once.
    var terminationGuard: TerminationGuard?
    /// `nil` until the first window started; installed into the main menu as soon as it is set.
    var codeFontBiggerAlias: CodeFontBiggerAlias? {
        didSet { codeFontBiggerAlias?.install(in: NSApp.mainMenu) }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let terminationGuard else {
            return .terminateNow
        }
        return terminationGuard.shouldTerminate { [weak sender] shouldQuit in
            sender?.reply(toApplicationShouldTerminate: shouldQuit)
        }
    }

    /// After every event: puts the ⌘= alias back if SwiftUI rebuilt the View menu (a no-op while it is in place).
    func applicationDidUpdate(_: Notification) {
        codeFontBiggerAlias?.install(in: NSApp.mainMenu)
    }
}
