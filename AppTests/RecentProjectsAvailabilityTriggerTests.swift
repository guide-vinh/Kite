import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// AUDIT3 WL3: File > Open Recent re-checks the recent folders when the menu bar begins tracking and when Kite becomes
/// active, not only when the Welcome window appears. A private notification center: nothing reaches the app's.
@MainActor
struct RecentProjectsAvailabilityTriggerTests {
    private let store = FakeSettingsStore()
    private let present = URL(filePath: "/projects/a", directoryHint: .isDirectory)
    private let gone = URL(filePath: "/projects/gone", directoryHint: .isDirectory)

    private func picker() -> ProjectPickerViewModel {
        store.set([gone, present], for: AppSettings.recentProjects)
        return ProjectPickerViewModel(
            store: store, picker: FakeFolderPicker(), validator: FakeFolderValidator(directories: [present]),
            appName: "KiteTest", logger: Logger(subsystem: "kite.tests", category: "RecentProjectsAvailability")
        )
    }

    @Test func mainMenuTrackingMarksAGoneFolderMissing() async throws {
        let center = NotificationCenter()
        let mainMenu = NSMenu(title: "Main")
        let picker = picker()
        let trigger = RecentProjectsAvailabilityTrigger(center: center, mainMenu: { mainMenu }) {
            await picker.refreshAvailability()
        }
        #expect(picker.recentItems.map(\.isAvailable) == [true, true], "never checked: shown as available")
        trigger.menuBeganTracking(mainMenu)
        await trigger.refreshTask?.value
        #expect(picker.recentItems == [
            RecentProjectItem(url: gone, isAvailable: false),
            RecentProjectItem(url: present, isAvailable: true),
        ])
    }

    @Test func startChecksOnceAndFollowsTheNotifications() async throws {
        let center = NotificationCenter()
        let mainMenu = NSMenu(title: "Main")
        let calls = CallRecorder<String>()
        let trigger = RecentProjectsAvailabilityTrigger(center: center, mainMenu: { mainMenu }) {
            calls.record("check")
        }
        trigger.start()
        await trigger.refreshTask?.value
        #expect(calls.values == ["check"], "checked at start")
        center.post(name: NSMenu.didBeginTrackingNotification, object: NSMenu(title: "Context"))
        await trigger.refreshTask?.value
        #expect(calls.values == ["check"], "a context menu holds no Open Recent")
        center.post(name: NSMenu.didBeginTrackingNotification, object: mainMenu)
        await trigger.refreshTask?.value
        #expect(calls.values == ["check", "check"])
        center.post(name: NSApplication.didBecomeActiveNotification, object: nil)
        await trigger.refreshTask?.value
        #expect(calls.values == ["check", "check", "check"])
        trigger.start()
        await trigger.refreshTask?.value
        #expect(calls.values.count == 3, "a second start does nothing")
    }
}
