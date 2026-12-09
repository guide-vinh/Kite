import AppKit
@testable import Kite
import Testing

/// TITLEZOOM: the action System Settings gives a title-bar double click, which points of a window's top band count,
/// and the monitor's pass-through of every other event. The real double clicks run on the hosted runner
/// (scripts/live-check/audit3/steps/titlezoom).
@MainActor
struct TitlebarDoubleClickTests {
    typealias Action = TitlebarDoubleClickAction
    typealias Target = TitlebarDoubleClickTarget

    @Test(arguments: [
        ("Maximize", Action.zoom), ("Fill", .zoom), ("Minimize", .minimize), ("None", .none), ("Something", .zoom),
    ])
    func storedValueGivesItsAction(value: String, expected: Action) {
        #expect(Action.resolve(action: value, legacyMinimize: false) == expected)
        #expect(Action.resolve(action: value, legacyMinimize: true) == expected) // The new key wins.
    }

    @Test
    func unsetValueFallsBackToTheOldMinimizeFlagThenZoom() {
        #expect(Action.resolve(action: nil, legacyMinimize: true) == .minimize)
        #expect(Action.resolve(action: nil, legacyMinimize: false) == .zoom)
    }

    @Test
    func currentReadsTheDefaultsAtEachCall() throws {
        let name = "TitlebarDoubleClickTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("Minimize", forKey: Action.SystemKey.action)
        #expect(Action.current(in: defaults) == .minimize)
        defaults.set("None", forKey: Action.SystemKey.action)
        #expect(Action.current(in: defaults) == .none)
    }

    /// The fresh read walks the same search list as the app's defaults (read only: no test writes the system's value;
    /// a change made while Kite runs is proven by the hosted row Z29).
    @Test
    func theFreshReadAgreesWithTheAppsDefaults() {
        #expect(Action.currentSystem() == Action.current(in: .standard))
    }

    @Test
    func bandIsTheTitleBarPlusTheGutterInAWindowWithAToolbar() {
        #expect(Target.bandHeight(titlebarHeight: 40, hasToolbar: true) == 40 + Layout.panelGutter)
        #expect(Target.bandHeight(titlebarHeight: 32, hasToolbar: false) == 32)
        #expect(Target.isInBand(distanceFromTop: 0, bandHeight: 48))
        #expect(Target.isInBand(distanceFromTop: 47.5, bandHeight: 48))
        #expect(!Target.isInBand(distanceFromTop: 48, bandHeight: 48))
        #expect(!Target.isInBand(distanceFromTop: -1, bandHeight: 48))
    }

    @Test
    func onlyAPlainDoubleClickCounts() {
        #expect(Target.isPlainDoubleClick(clickCount: 2, modifiers: []))
        #expect(Target.isPlainDoubleClick(clickCount: 2, modifiers: .capsLock))
        #expect(!Target.isPlainDoubleClick(clickCount: 1, modifiers: []))
        #expect(!Target.isPlainDoubleClick(clickCount: 3, modifiers: []))
        for held: NSEvent.ModifierFlags in [.command, .option, .control, .shift] {
            #expect(!Target.isPlainDoubleClick(clickCount: 2, modifiers: held))
        }
    }

    @Test
    func onlyADragViewOrBareTitleBarChromeIsEmpty() {
        typealias Hit = Target.Hit
        #expect(Target.isEmpty(Hit(isDragArea: true, isInContent: true, isInControl: false)))
        #expect(Target.isEmpty(Hit(isDragArea: false, isInContent: false, isInControl: false))) // The title bar.
        #expect(!Target.isEmpty(Hit(isDragArea: false, isInContent: true, isInControl: false))) // A SwiftUI tab.
        #expect(!Target.isEmpty(Hit(isDragArea: false, isInContent: false, isInControl: true))) // A traffic light.
        #expect(!Target.isEmpty(Hit(isDragArea: false, isInContent: true, isInControl: true)))
    }

    @Test
    func monitorInstallsOnceAndRemoves() {
        let installer = FakeEventMonitorInstaller()
        let monitor = TitlebarDoubleClickMonitor(installer: installer) { .zoom }
        monitor.install()
        monitor.install()
        #expect(installer.installCount == 1)
        #expect(installer.mask == TitlebarDoubleClickMonitor.eventMask)
        monitor.remove()
        #expect(installer.removeCount == 1)
        #expect(!monitor.isInstalled)
    }

    @Test(arguments: [1, 2])
    func clickOutsideAnyWindowGoesOnUnchanged(clickCount: Int) throws {
        let installer = FakeEventMonitorInstaller()
        var asked = 0
        let monitor = TitlebarDoubleClickMonitor(installer: installer) {
            asked += 1
            return .zoom
        }
        monitor.install()
        let event = try #require(NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 0, clickCount: clickCount, pressure: 1
        ))
        let handler = try #require(installer.handler)
        #expect(handler(event) === event)
        #expect(asked == 0) // The setting is read only for a double click on a band.
    }
}

