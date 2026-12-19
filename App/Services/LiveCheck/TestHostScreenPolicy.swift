#if DEBUG
    import CoreGraphics

    /// TESTHOSTSCREEN: where the test host (`make test`, `KITE_UNDER_TEST`) puts its windows so the person keeps the
    /// main display (the primary screen, with the menu bar). Debug builds only; pure, so tests pin it. Frames are Cocoa
    /// coordinates (origin bottom-left of the primary screen), as `NSScreen` gives them.
    ///
    /// The target is the largest screen other than the primary one, a window centred on its visible frame at its own
    /// size (`LiveCheckScreenPolicy.centred`). With the primary screen alone (the laptop on its own, a hosted runner)
    /// the window is put wholly outside every screen, to the right of them all, at its own size.
    enum TestHostScreenPolicy {
        /// One attached screen: its frame and visible frame.
        struct Screen: Equatable, Sendable {
            let frame: CGRect
            let visibleFrame: CGRect
        }

        /// The test host's own variable (passed as `TEST_RUNNER_KITE_TEST_HOST_SCREEN` to `xcodebuild test`):
        /// `offscreen` treats the machine as if it had the primary screen only, to check that case on a Mac with two.
        static let environmentVariable = "KITE_TEST_HOST_SCREEN"
        static let offScreenValue = "offscreen"

        /// The gap between the right edge of all screens and a window put off screen.
        static let offScreenGap: CGFloat = 200

        /// The screens a test-host window must not touch: the primary one (`screens[0]`), or every screen when there is
        /// no other one to use.
        static func protectedFrames(screens: [Screen], forceOffScreen: Bool = false) -> [CGRect] {
            guard let primary = screens.first else {
                return []
            }
            return secondary(of: screens, forceOffScreen: forceOffScreen) == nil
                ? screens.map(\.frame) : [primary.frame]
        }

        /// The frame `frame` gets: centred on the largest non-primary screen's visible frame, else off screen.
        static func targetFrame(for frame: CGRect, screens: [Screen], forceOffScreen: Bool = false) -> CGRect {
            if let target = secondary(of: screens, forceOffScreen: forceOffScreen) {
                return LiveCheckScreenPolicy.centred(frame, in: target.visibleFrame)
            }
            let all = screens.reduce(CGRect.null) { $0.union($1.frame) }
            let origin = all.isNull ? CGPoint.zero : CGPoint(x: all.maxX + offScreenGap, y: all.minY)
            return CGRect(origin: origin, size: frame.size)
        }

        /// Whether a window at `frame` must move: it touches a protected screen.
        static func needsPlacement(_ frame: CGRect, screens: [Screen], forceOffScreen: Bool = false) -> Bool {
            protectedFrames(screens: screens, forceOffScreen: forceOffScreen).contains { $0.intersects(frame) }
        }

        /// The largest screen after the primary one (the first of equals), `nil` with one screen or when forced off
        /// screen.
        static func secondary(of screens: [Screen], forceOffScreen: Bool = false) -> Screen? {
            guard !forceOffScreen else {
                return nil
            }
            return screens.dropFirst().reduce(nil) { best, screen in
                guard let best, area(best.frame) >= area(screen.frame) else {
                    return screen
                }
                return best
            }
        }

        private static func area(_ rect: CGRect) -> CGFloat {
            rect.width * rect.height
        }
    }
#endif
