import CoreGraphics
import LiveCheckCore
import Testing

/// SECONDSCREEN: the copy's windows go to the largest non-main screen (or the one `KITE_LIVE_CHECK_SCREEN` names),
/// and Cocoa / Quartz conversions hold for a secondary screen right of, above, or left of and below the main one.
struct ScreenSelectionTests {
    /// The built-in Retina display in points, the primary (menu bar) screen.
    static let laptop = ScreenGeometry(
        displayID: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 949)
    )

    static func external(id: UInt32 = 2, at origin: CGPoint, width: CGFloat = 2560, height: CGFloat = 1440)
        -> ScreenGeometry {
        let frame = CGRect(origin: origin, size: CGSize(width: width, height: height))
        // No menu bar on a secondary screen; a 70 pt Dock at its bottom.
        return ScreenGeometry(
            displayID: id, frame: frame,
            visibleFrame: CGRect(x: frame.minX, y: frame.minY + 70, width: width, height: height - 70)
        )
    }

    static let right = external(at: CGPoint(x: 1512, y: 0))
    static let above = external(at: CGPoint(x: 0, y: 982))
    static let leftBelow = external(at: CGPoint(x: -2560, y: -200))

    @Test func secondaryIsTheLargestNonMainScreen() throws {
        let small = Self.external(id: 3, at: CGPoint(x: -1920, y: 0), width: 1920, height: 1080)
        let screens = [Self.laptop, small, Self.right]
        #expect(try ScreenSelection.target(screens: screens, mainID: 1, choice: .secondary) == Self.right)
        #expect(try ScreenSelection.target(screens: screens, mainID: 2, choice: .secondary) == small)
        #expect(try ScreenSelection.target(screens: [Self.laptop, Self.right], mainID: 2, choice: .secondary)
            == Self.laptop)
        #expect(try ScreenSelection.target(screens: screens, mainID: 1, choice: .main) == Self.laptop)
        #expect(try ScreenSelection.target(screens: screens, mainID: 1, choice: .index(1)) == small)
        #expect(throws: ScreenSelection.Failure.indexOutOfRange(3, count: 3)) {
            try ScreenSelection.target(screens: screens, mainID: 1, choice: .index(3))
        }
    }

    @Test func aSingleScreenFallsBackToMainAndPassesNoArgument() throws {
        let target = try ScreenSelection.target(screens: [Self.laptop], mainID: 1, choice: .secondary)
        #expect(target == Self.laptop)
        #expect(ScreenSelection.launchArguments(target: target, mainID: 1, screens: [Self.laptop]).isEmpty)
        #expect(throws: ScreenSelection.Failure.noScreens) {
            try ScreenSelection.target(screens: [], mainID: nil, choice: .secondary)
        }
    }

    @Test func aNonMainTargetIsPassedByDisplayID() throws {
        let screens = [Self.laptop, Self.right]
        let target = try ScreenSelection.target(screens: screens, mainID: 1, choice: .secondary)
        #expect(ScreenSelection.launchArguments(target: target, mainID: 1, screens: screens)
            == [CopyHook.screenArgument, "2"])
        #expect(ScreenSelection.launchArguments(target: Self.laptop, mainID: 1, screens: screens).isEmpty)
        // An unknown main id counts the first screen as main.
        #expect(try ScreenSelection.target(screens: screens, mainID: 99, choice: .secondary) == Self.right)
    }

    /// The app's Debug-only placer reads the same argument (App/Services/LiveCheck/LiveCheckScreenPolicy.swift).
    @Test func theArgumentMatchesTheAppsPolicy() throws {
        let policy = try String(
            contentsOf: LiveFreeTests.appHook.appendingPathComponent("LiveCheckScreenPolicy.swift"), encoding: .utf8
        )
        #expect(policy.contains("\"\(CopyHook.screenArgument)\""))
    }

    @Test func theOverrideIsParsed() {
        #expect(ScreenChoice.parse(environment: [:]) == .secondary)
        #expect(ScreenChoice.parse(environment: [ScreenChoice.environmentKey: ""]) == .secondary)
        #expect(ScreenChoice.parse(environment: [ScreenChoice.environmentKey: "Main"]) == .main)
        #expect(ScreenChoice.parse(environment: [ScreenChoice.environmentKey: "secondary"]) == .secondary)
        #expect(ScreenChoice.parse(environment: [ScreenChoice.environmentKey: " 1 "]) == .index(1))
        #expect(ScreenChoice.parse(environment: [ScreenChoice.environmentKey: "-1"]) == nil)
        #expect(ScreenChoice.parse(environment: [ScreenChoice.environmentKey: "left"]) == nil)
    }

    @Test func secondaryRightOfMain() {
        let screens = [Self.laptop, Self.right]
        // Both tops line up at Quartz y 0 only when heights match; the taller external's top is above the laptop's.
        #expect(ScreenCoordinates.quartzFrame(of: Self.right, in: screens)
            == CGRect(x: 1512, y: 982 - 1440, width: 2560, height: 1440))
        #expect(ScreenCoordinates.quartzVisibleFrame(of: Self.right, in: screens)
            == CGRect(x: 1512, y: -458, width: 2560, height: 1370))
        let window = CGRect(x: 2000, y: 100, width: 1100, height: 700)
        #expect(ScreenCoordinates.screen(holdingQuartz: window, in: screens) == Self.right)
        #expect(ScreenCoordinates.lies(window, on: Self.right, in: screens))
        #expect(!ScreenCoordinates.lies(window, on: Self.laptop, in: screens))
    }

    @Test func secondaryAboveMainHasNegativeQuartzY() {
        let screens = [Self.laptop, Self.above]
        #expect(ScreenCoordinates.quartzFrame(of: Self.above, in: screens)
            == CGRect(x: 0, y: -1440, width: 2560, height: 1440))
        let window = CGRect(x: 300, y: -1000, width: 1100, height: 700)
        #expect(ScreenCoordinates.screen(holdingQuartz: window, in: screens) == Self.above)
        // A window on the laptop is held by the laptop.
        let low = CGRect(x: 100, y: 100, width: 800, height: 600)
        #expect(ScreenCoordinates.screen(holdingQuartz: low, in: screens) == Self.laptop)
    }

    @Test func secondaryWithNegativeOrigin() {
        let screens = [Self.laptop, Self.leftBelow]
        let quartz = ScreenCoordinates.quartzFrame(of: Self.leftBelow, in: screens)
        #expect(quartz == CGRect(x: -2560, y: 982 - 1240, width: 2560, height: 1440))
        #expect(ScreenCoordinates.cocoa(fromQuartz: quartz, primaryHeight: 982) == Self.leftBelow.frame)
        let window = CGRect(x: -2000, y: 400, width: 1100, height: 700)
        #expect(ScreenCoordinates.screen(holdingQuartz: window, in: screens) == Self.leftBelow)
        #expect(ScreenCoordinates.screen(holdingQuartz: CGRect(x: 5000, y: 5000, width: 10, height: 10),
                                         in: screens) == nil)
        // The primary is the screen at (0, 0) whatever the list order.
        #expect(ScreenCoordinates.primary(of: [Self.leftBelow, Self.laptop]) == Self.laptop)
    }
}
