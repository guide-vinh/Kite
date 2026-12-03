import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Review C-m6: a disabled Settings switch is drawn off whatever is stored (B-m6, the UX2-38 rule), and VoiceOver
/// reads what is drawn: the style's accessibility representation is bound to the same `showsOn` as the knob.
///
/// The test host builds no SwiftUI accessibility tree (no assistive client is attached: the hosting view reports no
/// children), so the hosted check is on the pixels the real view draws: a disabled switch stored on is drawn exactly as
/// one stored off, unlike an enabled one, and its knob is dimmed (the view, not only the pure style functions).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SettingsSwitchAccessibilityTests {
    private static let size = NSSize(width: 120, height: 60)

    private struct Hosted: View {
        @State var isOn: Bool
        let isEnabled: Bool

        var body: some View {
            SettingsSwitch(isOn: $isOn, title: Text(verbatim: "Scroll to bottom on input"))
                .disabled(!isEnabled)
                .padding()
        }
    }

    /// The window's pixels with the switch stored `isOn`, enabled or not, in light or dark mode.
    private func pixels(isOn: Bool, isEnabled: Bool, appearance: NSAppearance.Name) throws -> Data {
        let view = Hosted(isOn: isOn, isEnabled: isEnabled).environment(\.palette, Palette(theme: .kiteSky))
        let window = HostingWindowFactory.makeWindow(with: view, size: Self.size, appearance: appearance)
        defer { window.close() }
        window.layoutIfNeeded()
        window.displayIfNeeded()
        let content = try #require(window.contentView)
        let bitmap = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: bitmap)
        return try #require(bitmap.tiffRepresentation)
    }

    /// The drawing B-m6 introduced, held by the view itself; C-m6 binds the representation to the same value.
    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func aDisabledSwitchStoredOnIsDrawnOff(appearance: NSAppearance.Name) throws {
        let disabledOn = try pixels(isOn: true, isEnabled: false, appearance: appearance)
        let disabledOff = try pixels(isOn: false, isEnabled: false, appearance: appearance)
        let enabledOn = try pixels(isOn: true, isEnabled: true, appearance: appearance)
        let enabledOff = try pixels(isOn: false, isEnabled: true, appearance: appearance)
        #expect(disabledOn == disabledOff, "drawn off whatever is stored")
        #expect(enabledOn != enabledOff, "an enabled switch shows its value")
        #expect(disabledOff != enabledOff, "the disabled knob is dimmed")
    }
}
