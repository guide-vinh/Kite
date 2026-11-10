import AppKit
import Foundation
import Testing

/// The test host's scroller style pin (step 41b): the scheme's test action launches the host with
/// `-AppleShowScrollBars WhenScrolling`, so `NSScroller.preferredScrollerStyle` stays `.overlay` even after the main
/// run loop has run for longer than AppKit needs to learn of an attached mouse (with System Settings "Show scroll
/// bars" = "Automatically" it turns `.legacy` after about a second). The pin lives in the process's argument domain
/// only: no defaults domain is written.
@MainActor
struct TestHostScrollerStyleTests {
    /// Longer than AppKit takes to re-read the preferred scroller style after launch (about a second, step 41b).
    static let runLoopSpin: TimeInterval = 2.5
    static let key = "AppleShowScrollBars"
    static let pinnedValue = "WhenScrolling"

    @Test func scrollersStayOverlayAfterTheRunLoopRan() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: Self.runLoopSpin))
        #expect(NSScroller.preferredScrollerStyle == .overlay)
    }

    @Test func thePinComesFromTheLaunchArguments() {
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        #expect(arguments[Self.key] as? String == Self.pinnedValue)
    }
}
