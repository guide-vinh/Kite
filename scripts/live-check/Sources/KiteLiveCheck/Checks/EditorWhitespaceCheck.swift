import Foundation
import LiveCheckCore

/// U — Show whitespace, in editor-sample/Sample.swift, in both appearances. Drives: View > Show Whitespace (AXPress),
/// Settings > Editor (read), a relaunch with the other appearance (`-AppleInterfaceStyle`, never the system setting)
/// and back. Asserts: the menu checkmark, the Settings switch following it (one app-wide setting), the window
/// screenshot changing in at least `EditorLimits.whitespaceMinChangedPixels` pixels when it turns on, the setting
/// kept in the other appearance. The look (dots, the tab's arrow, dimmed, visible in both) needs a person.
struct EditorWhitespaceCheck: Check {
    let id = "U"
    static let menu = [EditorLabels.viewMenu, EditorLabels.showWhitespace]

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let project = FixtureContents.editorSample
        let original = context.appearance
        let other: Appearance = original == .light ? .dark : .light
        let fixtures = EditorFixtures(context: context)
        return try await driver.session([project], restore: fixtures.restoreEditorSample, cleanup: {
            try await putBack(driver, project, original)
        }) { verdict in
            try await driver.openEditor(
                FixtureContents.sampleSwiftFile,
                in: project,
                expecting: FixtureContents.sampleSwift
            )
            try await turnOn(driver, project, &verdict)
            try await driver.relaunch(other, showing: project)
            try await driver.openEditor(
                FixtureContents.sampleSwiftFile,
                in: project,
                expecting: FixtureContents.sampleSwift
            )
            verdict.expect(
                try driver.isChecked(Self.menu),
                "Show Whitespace still on after relaunching \(other.rawValue)"
            )
            try await driver.screenshot("whitespace shown, \(other.rawValue)")
            try driver.gate.pressMenuItem(Self.menu)
            await verdict.expect(try driver.waitForCheck(Self.menu, false), "View > Show Whitespace turned off again")
            verdict.needsPerson(
                "spaces drawn as dots and the tab of the return line as an arrow, dimmed, visible in \(original.rawValue) "
                    + "and \(other.rawValue) (drawing, not observable by AX): see the screenshots"
            )
        }
    }

    /// Show Whitespace off and the starting appearance, whatever step the check reached.
    private func putBack(_ driver: EditorDriver, _ project: String, _ original: Appearance) async throws {
        if try driver.isChecked(Self.menu) {
            try driver.gate.pressMenuItem(Self.menu)
            _ = try await driver.waitForCheck(Self.menu, false)
        }
        if driver.context.appearance != original {
            try await driver.relaunchBack(to: original, closing: project)
        }
    }

    private func turnOn(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        try driver.placeCaret(0, in: project)
        verdict.expect(try !(driver.isChecked(Self.menu)), "View > Show Whitespace unchecked before")
        let off = try await driver.screenshot("whitespace hidden, \(driver.context.appearance.rawValue)")
        try driver.gate.pressMenuItem(Self.menu)
        await verdict.expect(
            try driver.waitForCheck(Self.menu, true),
            "View > Show Whitespace checked after pressing it"
        )
        let on = try await driver.screenshot("whitespace shown, \(driver.context.appearance.rawValue)")
        compare(off, on, &verdict)
        let settings = EditorSettings(driver: driver)
        try await settings.open(tab: EditorLabels.settingsTabEditor)
        verdict.expect(
            try settings.isOn(EditorLabels.showWhitespaceSetting),
            "Settings > Editor \"\(EditorLabels.showWhitespaceSetting)\" is on too"
        )
        try await settings.close()
    }

    private func compare(_ off: URL?, _ on: URL?, _ verdict: inout EditorVerdict) {
        guard let off, let on, let before = try? PNGCodec.read(off), let after = try? PNGCodec.read(on) else {
            // try?: an unreadable screenshot is reported as a person part, not as a failure of the copy.
            verdict.needsPerson("no usable screenshots to compare (Screen Recording permission?)")
            return
        }
        guard let changed = EditorImageCompare.changedPixels(before, after) else {
            verdict.needsPerson("the window changed size between the screenshots: no comparison")
            return
        }
        verdict.expect(
            changed >= EditorLimits.whitespaceMinChangedPixels,
            "turning it on changed \(changed) pixels of the window (want ≥ \(EditorLimits.whitespaceMinChangedPixels))"
        )
    }
}
