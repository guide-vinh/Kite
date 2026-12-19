#if DEBUG
    import CoreGraphics
    @testable import Kite
    import Testing

    /// SECONDSCREEN: the copy places windows only with the screen argument, centred on the target screen's visible
    /// frame at their own size, and leaves a check's moves on that screen alone.
    struct LiveCheckScreenPolicyTests {
        static let copy = "com.kite.app.agentcheck"
        static let argument = LiveCheckScreenPolicy.launchArgument

        @Test func readsTheDisplayOnlyInTheCopy() {
            #expect(LiveCheckScreenPolicy.displayID(bundleID: Self.copy, arguments: ["x", Self.argument, "4"]) == 4)
            #expect(LiveCheckScreenPolicy
                .displayID(bundleID: "com.kite.app", arguments: ["x", Self.argument, "4"]) == nil)
            #expect(LiveCheckScreenPolicy.displayID(bundleID: Self.copy, arguments: ["x", Self.argument]) == nil)
            #expect(LiveCheckScreenPolicy.displayID(bundleID: Self.copy, arguments: [Self.argument, "left"]) == nil)
            #expect(LiveCheckScreenPolicy.displayID(bundleID: Self.copy, arguments: ["x"]) == nil)
        }

        /// SPARKLEINSTALL: a launch without arguments (Sparkle's relaunch) takes the display from the environment; the
        /// argument wins when both are there; Kite itself never reads either.
        @Test func aLaunchWithoutArgumentsTakesTheDisplayFromTheEnvironment() {
            let environment = [LiveCheckScreenPolicy.environmentVariable: "7"]
            #expect(LiveCheckScreenPolicy
                .displayID(bundleID: Self.copy, arguments: ["x"], environment: environment) == 7)
            #expect(LiveCheckScreenPolicy.displayID(
                bundleID: Self.copy, arguments: ["x", Self.argument, "4"], environment: environment
            ) == 4)
            #expect(LiveCheckScreenPolicy
                .displayID(bundleID: "com.kite.app", arguments: [], environment: environment) == nil)
            #expect(LiveCheckScreenPolicy.displayID(
                bundleID: Self.copy, arguments: [], environment: [LiveCheckScreenPolicy.environmentVariable: "main"]
            ) == nil)
        }

        @Test func centresOnTheVisibleFrameAndClampsTheSize() {
            // A secondary screen right of the main one, with a Dock at its bottom (Cocoa coordinates).
            let visible = CGRect(x: 1512, y: 70, width: 2560, height: 1370)
            let window = CGRect(x: 100, y: 100, width: 1100, height: 728)
            #expect(LiveCheckScreenPolicy.centred(window, in: visible) == CGRect(
                x: 2242,
                y: 391,
                width: 1100,
                height: 728
            ))
            let huge = CGRect(x: 0, y: 0, width: 3000, height: 2000)
            #expect(LiveCheckScreenPolicy.centred(huge, in: visible) == visible)
            // A screen left of and below the main one has negative coordinates.
            let negative = CGRect(x: -2560, y: -200, width: 2560, height: 1440)
            #expect(LiveCheckScreenPolicy.centred(window, in: negative) == CGRect(
                x: -1830,
                y: 156,
                width: 1100,
                height: 728
            ))
        }

        @Test func placesNewWindowsOffTheScreenAndMovedOnesThatLeftIt() {
            let screen = CGRect(x: 1512, y: 0, width: 2560, height: 1440)
            let onMain = CGRect(x: 200, y: 100, width: 1100, height: 728)
            let onTarget = CGRect(x: 2000, y: 300, width: 1100, height: 728)
            let straddling = CGRect(x: 1000, y: 300, width: 1100, height: 728)
            #expect(LiveCheckScreenPolicy.needsPlacement(onMain, isNew: true, screenFrame: screen))
            #expect(!LiveCheckScreenPolicy.needsPlacement(onTarget, isNew: true, screenFrame: screen))
            #expect(LiveCheckScreenPolicy.needsPlacement(straddling, isNew: true, screenFrame: screen))
            #expect(!LiveCheckScreenPolicy.needsPlacement(straddling, isNew: false, screenFrame: screen))
            #expect(LiveCheckScreenPolicy.needsPlacement(onMain, isNew: false, screenFrame: screen))
        }
    }
#endif
