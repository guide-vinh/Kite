#if DEBUG
    import AppKit
    import os

    /// TESTHOSTSCREEN: in the test host (`make test`: the Debug Kite.app hosting `KiteTests`, `KITE_UNDER_TEST`) every
    /// top-level window, the app's own (Welcome, project, Settings) and the tests' (`NSWindow`, hosting windows), is
    /// moved off the primary screen just before AppKit orders it in (`+Order`), so the person keeps the main display
    /// while tests run: onto the largest other screen, else wholly off screen (`TestHostScreenPolicy`). Debug builds
    /// only; the app delegate starts it once per process, in the test host only.
    extension LiveCheckWindowPlacer {
        /// The started placer in the test host, `nil` in any other launch.
        static func installForTestHost(environment: [String: String], logger: Logger) -> LiveCheckWindowPlacer? {
            guard AppActivator.isTestHost(environment) else {
                return nil
            }
            let forceOffScreen =
                environment[TestHostScreenPolicy.environmentVariable] == TestHostScreenPolicy.offScreenValue
            let placer = LiveCheckWindowPlacer(mode: .testHost(forceOffScreen: forceOffScreen), logger: logger)
            placer.start()
            if !exchangeConstraining() {
                logger
                    .error("Test-host window placer: NSWindow frame constraining not found; off-screen windows return")
            }
            if !exchange(
                #selector(NSWindow.setFrame(_:display:)),
                with: #selector(NSWindow.testHostSetFrame(_:display:))
            ) {
                logger.error("Test-host window placer: NSWindow setFrame not found; shown windows may be moved back")
            }
            logger.info("Test-host window placer started, off screen forced: \(forceOffScreen, privacy: .public)")
            return placer
        }

        /// A window shown or about to be shown that touches a protected screen goes to the policy's frame. A hidden
        /// window is left alone (tests read and set frames of windows they never show).
        func testHostPlacement(of window: NSWindow, isOrdering: Bool, forceOffScreen: Bool) -> CGRect? {
            guard window.isVisible || isOrdering else {
                return nil
            }
            let screens = NSScreen.screens.map {
                TestHostScreenPolicy.Screen(frame: $0.frame, visibleFrame: $0.visibleFrame)
            }
            guard TestHostScreenPolicy.needsPlacement(window.frame, screens: screens, forceOffScreen: forceOffScreen)
            else {
                return nil
            }
            return TestHostScreenPolicy.targetFrame(for: window.frame, screens: screens, forceOffScreen: forceOffScreen)
        }

        /// Ordinary windows of any style (tests use borderless ones too) and child panels (a hint whose parent window
        /// was never shown would sit alone on the main screen), not sheets, full-screen windows, the menu bar extra's
        /// status item, menus or other system-level windows above floating panels.
        static func isTestHostPlaceable(_ window: NSWindow) -> Bool {
            !window.isSheet && !window.styleMask.contains(.fullScreen)
                && window.level.rawValue <= NSWindow.Level.floating.rawValue
        }

        /// The frame a shown test-host window gets instead of `frame` when `frame` touches a protected screen (a test
        /// or SwiftUI moving a shown window there); `frame` otherwise.
        static func testHostFrame(_ frame: CGRect, for window: NSWindow) -> CGRect {
            guard window.isVisible, isTestHostPlaceable(window) else {
                return frame
            }
            let forceOffScreen = getenv(TestHostScreenPolicy.environmentVariable).map { String(cString: $0) }
                == TestHostScreenPolicy.offScreenValue
            let screens = NSScreen.screens.map {
                TestHostScreenPolicy.Screen(frame: $0.frame, visibleFrame: $0.visibleFrame)
            }
            guard TestHostScreenPolicy.needsPlacement(frame, screens: screens, forceOffScreen: forceOffScreen) else {
                return frame
            }
            return TestHostScreenPolicy.targetFrame(for: frame, screens: screens, forceOffScreen: forceOffScreen)
        }

        /// AppKit pulls a titled window back onto a screen when it is ordered in (`constrainFrameRect(_:to:)`); in the
        /// test host a frame that touches no screen at all is kept, so a window put off screen stays there. Exchanged
        /// once.
        static func exchangeConstraining() -> Bool {
            exchange(
                #selector(NSWindow.constrainFrameRect(_:to:)),
                with: #selector(NSWindow.testHostConstrainFrameRect(_:to:))
            )
        }

        /// Exchanges two `NSWindow` methods once; `false` when either is missing.
        private static func exchange(_ original: Selector, with replacement: Selector) -> Bool {
            guard let originalMethod = class_getInstanceMethod(NSWindow.self, original),
                  let replacementMethod = class_getInstanceMethod(NSWindow.self, replacement)
            else { return false }
            method_exchangeImplementations(originalMethod, replacementMethod)
            return true
        }
    }

    fileprivate extension NSWindow {
        /// After `LiveCheckWindowPlacer.exchangeConstraining`, AppKit's `constrainFrameRect(_:to:)` runs this, and the
        /// call inside reaches AppKit's own implementation.
        @objc func testHostConstrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
            guard NSScreen.screens.contains(where: { $0.frame.intersects(frameRect) }) else {
                return frameRect
            }
            return testHostConstrainFrameRect(frameRect, to: screen)
        }

        /// After the exchange, AppKit's `setFrame(_:display:)` runs this: a shown window is never moved onto a
        /// protected screen (`LiveCheckWindowPlacer.testHostFrame`); the call inside reaches AppKit's own
        /// implementation.
        @objc func testHostSetFrame(_ frameRect: NSRect, display: Bool) {
            testHostSetFrame(LiveCheckWindowPlacer.testHostFrame(frameRect, for: self), display: display)
        }
    }
#endif
