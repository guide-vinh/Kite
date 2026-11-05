@testable import Kite
import SwiftUI
import Testing

/// The keys of the Settings switch and segmented control (piece E4), as pure rules.
struct SettingsControlKeysTests {
    @Test func switchHandlesSpaceOnly() {
        #expect(SettingsControlKeys.switchKeys == [.space])
    }

    @Test func arrowsStepBackAndForward() {
        #expect(SettingsControlKeys.step(for: .leftArrow) == .previous)
        #expect(SettingsControlKeys.step(for: .upArrow) == .previous)
        #expect(SettingsControlKeys.step(for: .rightArrow) == .next)
        #expect(SettingsControlKeys.step(for: .downArrow) == .next)
        #expect(SettingsControlKeys.step(for: .space) == nil)
        #expect(SettingsControlKeys.segmentedKeys == [.leftArrow, .rightArrow, .upArrow, .downArrow])
    }

    @Test func steppingStopsAtTheEnds() {
        let options = AppearancePreference.allCases
        #expect(SettingsControlKeys.option(from: .system, in: options, step: .next) == .light)
        #expect(SettingsControlKeys.option(from: .light, in: options, step: .next) == .dark)
        #expect(SettingsControlKeys.option(from: .dark, in: options, step: .next) == .dark)
        #expect(SettingsControlKeys.option(from: .dark, in: options, step: .previous) == .light)
        #expect(SettingsControlKeys.option(from: .system, in: options, step: .previous) == .system)
        #expect(SettingsControlKeys.option(from: .dark, in: [AppearancePreference.system], step: .next) == .dark)
    }
}
