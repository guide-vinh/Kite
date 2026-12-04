import AppKit
import LiveCheckCore

/// SECONDSCREEN: the Mac's screens now (`NSScreen.screens`, read fresh each time: a display can be plugged in or out
/// between launches) and the screen the copy's windows go to (`ScreenSelection`, `KITE_LIVE_CHECK_SCREEN`).
@MainActor
enum ScreenReader {
    static func screens() -> [ScreenGeometry] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return nil
            }
            return ScreenGeometry(displayID: number.uint32Value, frame: screen.frame, visibleFrame: screen.visibleFrame)
        }
    }

    /// The main screen's display id: `NSScreen.main` (the harness has no window, so the screen with the menu bar).
    static func mainID() -> UInt32? {
        (NSScreen.main?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    /// The copy's screen launch arguments and a line for the log; empty arguments when the target is the main screen.
    static func copyArguments(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) throws -> (arguments: [String], note: String) {
        guard let choice = ScreenChoice.parse(environment: environment) else {
            throw ScreenSelection.Failure.badChoice(environment[ScreenChoice.environmentKey] ?? "")
        }
        let screens = screens()
        let main = mainID()
        let target = try ScreenSelection.target(screens: screens, mainID: main, choice: choice)
        return (
            ScreenSelection.launchArguments(target: target, mainID: main, screens: screens),
            ScreenSelection.describe(target, mainID: main, screenCount: screens.count)
        )
    }

    /// The screen holding most of `frame` (Quartz coordinates: an AX frame), the primary one when none does.
    static func screen(holding frame: CGRect) -> (screen: ScreenGeometry, all: [ScreenGeometry])? {
        let all = screens()
        guard let screen = ScreenCoordinates.screen(holdingQuartz: frame, in: all)
            ?? ScreenCoordinates.primary(of: all) else { return nil }
        return (screen, all)
    }
}
