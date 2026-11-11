import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// K — Light/dark and large text, project in-sync. Drives: one relaunch per appearance with `-AppleInterfaceStyle`
/// (the system setting is never changed), Settings > Appearance > Text size Extra Large by AXPress, then back to
/// the starting appearance and text size. Asserts: the dark launch's window screenshot is darker than the light one by
/// `EditorLimits.darkLuminanceGap`, and Extra Large is selected in each launch. Whether text is cut or overlaps is
/// drawing (Accessibility keeps the full text of a truncated label): a person judges the screenshots, helped by the
/// list of static texts that lie partly outside their window.
struct EditorAppearanceCheck: Check {
    let id = "K"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let project = FixtureContents.inSyncRepo
        let original = context.appearance
        let settings = EditorSettings(driver: driver)
        var textSize: String?
        return try await driver.session([project], restore: {}, cleanup: {
            if let textSize {
                try await settings.open(tab: EditorLabels.settingsTabAppearance)
                try await settings.choose(textSize, in: EditorLabels.textSize)
                try await settings.close()
            }
            if driver.context.appearance != original {
                try await driver.relaunchBack(to: original, closing: project)
            }
        }) { verdict in
            var luminance: [Appearance: Double] = [:]
            for appearance in Appearance.allCases {
                if driver.context.appearance != appearance {
                    try await driver.relaunch(appearance, showing: project)
                }
                try await settings.open(tab: EditorLabels.settingsTabAppearance)
                let before = try await settings.choose(EditorLabels.extraLarge, in: EditorLabels.textSize)
                textSize = textSize ?? before
                let size = try settings.segment(EditorLabels.textSize)
                verdict.expect(size == EditorLabels.extraLarge, "\(appearance.rawValue): text size \(size ?? "?")")
                partlyOutside(driver, appearance, &verdict)
                try await settings.close()
                luminance[appearance] = try await meanLuminance(driver, appearance)
            }
            compare(luminance, &verdict)
            verdict
                .needsPerson(
                    "no text cut or overlapping in Light and Dark at Extra Large (drawing): see the screenshots"
                )
        }
    }

    /// Static texts that lie partly outside their window are named for the person (a scrolled list legitimately has
    /// rows outside, so this is evidence, not a decision).
    private func partlyOutside(_ driver: EditorDriver, _ appearance: Appearance, _ verdict: inout EditorVerdict) {
        var outside: [String] = []
        for window in driver.app.windows {
            guard let bounds = EditorAX.frame(window) else { continue }
            for text in EditorAX.all(under: window, { $0.role == kAXStaticTextRole }) {
                guard let frame = EditorAX.frame(text), frame.intersects(bounds),
                      !EditorGeometry.contains(bounds, frame)
                else { continue }
                outside.append("\"\(EditorAX.names(text).first ?? "?")\" \(EditorGeometry.describe(frame))")
            }
        }
        if !outside.isEmpty {
            verdict
                .needsPerson(
                    "\(appearance.rawValue): texts partly outside their window: \(outside.joined(separator: ", "))"
                )
        }
    }

    private func meanLuminance(_ driver: EditorDriver, _ appearance: Appearance) async throws -> Double? {
        guard let url = try await driver.screenshot("in-sync, \(appearance.rawValue), Extra Large") else { return nil }
        // try?: an unreadable screenshot leaves the comparison to a person instead of failing the copy.
        return (try? PNGCodec.read(url)).flatMap(EditorImageCompare.meanLuminance)
    }

    private func compare(_ luminance: [Appearance: Double], _ verdict: inout EditorVerdict) {
        guard let light = luminance[.light], let dark = luminance[.dark] else {
            verdict.needsPerson("no usable screenshots to compare light and dark (Screen Recording permission?)")
            return
        }
        verdict.expect(
            light - dark >= EditorLimits.darkLuminanceGap,
            "dark launch darker: mean luminance light \(Int(light)), dark \(Int(dark))"
        )
    }
}
