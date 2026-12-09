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
    func controlsUnderThePointerKeepTheirClicks() {
        #expect(Target.isEmpty(roles: []))
        #expect(Target.isEmpty(roles: [.group, .scrollArea, .tabGroup, .group]))
        #expect(Target.isEmpty(roles: [.staticText, .group])) // A title text, as in a real title bar.
        #expect(!Target.isEmpty(roles: [.button]))
        #expect(!Target.isEmpty(roles: [.staticText, .radioButton, .tabGroup])) // A tab's label.
        #expect(!Target.isEmpty(roles: [.image, .group, .checkBox]))
        #expect(!Target.isEmpty(roles: [.textField]))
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
