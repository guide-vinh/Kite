import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Step 49 fix round 1 item 6: a disabled Settings row (`SettingsRow`, so every `SettingsSwitchRow` too) dims its
/// title and hint, not only its switch, with the system's disabled text colour, in every theme, light and dark.
@MainActor
struct SettingsRowDisabledStyleTests {
    @Test(arguments: ThemeID.allCases)
    func aDisabledRowsTitleAndHintUseTheDisabledColour(theme: ThemeID) {
        let palette = Palette(theme: theme)
        #expect(SettingsRowTextColors.title(in: palette, isEnabled: false) == palette.disabledLabel)
        #expect(SettingsRowTextColors.hint(in: palette, isEnabled: false) == palette.disabledLabel)
        #expect(SettingsRowTextColors.title(in: palette, isEnabled: true) == palette.label)
        #expect(SettingsRowTextColors.hint(in: palette, isEnabled: true) == palette.secondaryLabel)
    }

    /// The disabled colour is the system's semantic one and is lighter than the enabled text in light mode and
    /// darker in dark mode (it reads as dimmed in both).
    @Test(arguments: ThemeID.allCases)
    func theDisabledColourIsDimmerThanTheEnabledTextInLightAndDark(theme: ThemeID) throws {
        let palette = Palette(theme: theme)
        #expect(palette.disabledLabel == Color(nsColor: .disabledControlTextColor))
        for appearanceName in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = try #require(NSAppearance(named: appearanceName))
            let disabled = try Self.contrast(NSColor(palette.disabledLabel), appearance: appearance)
            let title = try Self.contrast(NSColor(palette.label), appearance: appearance)
            let hint = try Self.contrast(NSColor(palette.secondaryLabel), appearance: appearance)
            #expect(disabled < title, "\(theme) \(appearanceName.rawValue)")
            #expect(disabled < hint, "\(theme) \(appearanceName.rawValue)")
        }
    }

    /// The colour's distance from the window background, in luminance, in `appearance` (alpha applied).
    private static func contrast(_ color: NSColor, appearance: NSAppearance) throws -> Double {
        var resolved: NSColor?
        var background: NSColor?
        appearance.performAsCurrentDrawingAppearance {
            resolved = color.usingColorSpace(.sRGB)
            background = NSColor.windowBackgroundColor.usingColorSpace(.sRGB)
        }
        let foreground = try #require(resolved)
        let base = try #require(background)
        let alpha = Double(foreground.alphaComponent)
        let blended = Self.luminance(foreground) * alpha + Self.luminance(base) * (1 - alpha)
        return abs(blended - Self.luminance(base))
    }

    private static func luminance(_ color: NSColor) -> Double {
        0.2126 * Double(color.redComponent) + 0.7152 * Double(color.greenComponent)
            + 0.0722 * Double(color.blueComponent)
    }
}
