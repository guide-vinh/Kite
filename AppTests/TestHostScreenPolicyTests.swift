#if DEBUG
    import CoreGraphics
    @testable import Kite
    import Testing

    /// TESTHOSTSCREEN: the test host's windows go to the largest screen other than the primary one, centred at their
    /// own size, else wholly off every screen; a window moves only when it touches a protected screen.
    struct TestHostScreenPolicyTests {
        typealias Policy = TestHostScreenPolicy

        /// This Mac's layout (2026-12-05): the built-in display (primary, menu bar) and a larger display to its right.
        static let builtIn = Policy.Screen(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982), visibleFrame: CGRect(
                x: 0,
                y: 87,
                width: 1512,
                height: 862
            )
        )
        static let large = Policy.Screen(
            frame: CGRect(x: 1512, y: -34, width: 1920, height: 1080),
            visibleFrame: CGRect(x: 1512, y: -34, width: 1920, height: 1050)
        )
        static let small = Policy.Screen(
            frame: CGRect(x: -1024, y: 0, width: 1024, height: 768),
            visibleFrame: CGRect(x: -1024, y: 0, width: 1024, height: 768)
        )
        static let window = CGRect(x: 120, y: 140, width: 640, height: 480)

        @Test func aWindowGoesToTheCentreOfTheLargestOtherScreen() {
            let screens = [Self.builtIn, Self.small, Self.large]
            let target = Policy.targetFrame(for: Self.window, screens: screens)
            #expect(target == CGRect(x: 2152, y: 251, width: 640, height: 480))
            #expect(Self.large.visibleFrame.contains(target))
            #expect(!target.intersects(Self.builtIn.frame))
            #expect(Policy.secondary(of: screens) == Self.large)
        }

        @Test func aWindowLargerThanTheTargetIsClampedToItsVisibleFrame() {
            let huge = CGRect(x: 0, y: 0, width: 2400, height: 1400)
            #expect(Policy.targetFrame(for: huge, screens: [Self.builtIn, Self.large]) == Self.large.visibleFrame)
        }

        @Test func withThePrimaryScreenAloneAWindowGoesOffEveryScreen() {
            for screens in [[Self.builtIn], [Self.builtIn, Self.large]] {
                let forced = screens.count > 1
                let target = Policy.targetFrame(for: Self.window, screens: screens, forceOffScreen: forced)
                #expect(target.size == Self.window.size)
                #expect(!screens.contains { $0.frame.intersects(target) })
                #expect(Policy.protectedFrames(screens: screens, forceOffScreen: forced) == screens.map(\.frame))
                #expect(!Policy.needsPlacement(target, screens: screens, forceOffScreen: forced))
            }
        }

        @Test func onlyAWindowTouchingTheProtectedScreenMoves() {
            let screens = [Self.builtIn, Self.large]
            #expect(Policy.protectedFrames(screens: screens) == [Self.builtIn.frame])
            #expect(Policy.needsPlacement(Self.window, screens: screens))
            let straddling = CGRect(x: 1400, y: 200, width: 400, height: 300)
            #expect(Policy.needsPlacement(straddling, screens: screens))
            let onLarge = CGRect(x: 1600, y: 100, width: 400, height: 300)
            #expect(!Policy.needsPlacement(onLarge, screens: screens))
            #expect(!Policy.needsPlacement(Policy.targetFrame(for: Self.window, screens: screens), screens: screens))
        }

        @Test func noScreensProtectNothing() {
            #expect(Policy.protectedFrames(screens: []).isEmpty)
            #expect(!Policy.needsPlacement(Self.window, screens: []))
        }
    }
#endif
