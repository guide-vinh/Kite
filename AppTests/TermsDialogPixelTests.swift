import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// LIVE018 saw the launch dialog's Accept drawn grey like Quit Kite: the copy was not the active app, and an inactive
/// window draws every button grey. In the key window of the active app (`controlActiveState` `.key`, which a test
/// window cannot get from the system), Accept is the default button with the accent fill and Quit Kite a plain one:
/// measured in pixels inside each button's own frame (its edge, where a focus ring may sit, left out), in light and
/// dark. A grey button has no saturated pixel; Quit Kite only its tinted title.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct TermsDialogPixelTests {
    /// A pixel counts as tinted when its channels spread at least this far (grey: about 0).
    private static let saturation = 0.3
    /// The share of a button's pixels that must be tinted for an accent fill (its title and rounded corners aside).
    private static let filledShare = 0.4
    /// The most a plain button may have: its title takes the app's tint (the accent), its fill does not
    /// (measured: 15%).
    private static let plainShare = 0.25
    /// Points left out at each button's edge: a keyboard focus ring may sit there.
    private static let edgeInset: CGFloat = 4
    private static let palette = Palette(theme: .kiteSky)

    private func tintedShare(of button: NSObject, in window: NSWindow) throws -> Double {
        let content = try #require(window.contentView)
        let frame = content.convert(
            window.convertFromScreen(AccessibilityNodeInfo(node: button).screenFrame),
            from: nil
        )
        let top = (content.isFlipped ? frame : NSRect(
            x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height
        )).insetBy(dx: Self.edgeInset, dy: Self.edgeInset)
        let colors = PixelProbe.colors(in: window, rect: top)
        try #require(!colors.isEmpty)
        let tinted = colors.filter { color in
            max(color.red, color.green, color.blue) - min(color.red, color.green, color.blue) >= Self.saturation
        }
        return Double(tinted.count) / Double(colors.count)
    }

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func acceptHasTheAccentFillAndQuitKiteDoesNot(appearance: NSAppearance.Name) async throws {
        LayoutElementCollector.enableAccessibility()
        let content = TermsDialog(mode: .launch(accept: {}, quit: {}))
            .environment(\.palette, Self.palette)
            .environment(\.controlActiveState, .key)
            .tint(Self.palette.accent) // As the app's windows (`AppThemeModifier`).
            .background(Color(nsColor: .windowBackgroundColor))
        let window = SnapshotRenderer.window(
            with: content, appearance: appearance, size: NSHostingView(rootView: content).fittingSize
        )
        window.makeKeyAndOrderFront(nil)
        let probe = SheetProbe()
        let accept = try #require(await probe.button(TermsText.accept(), in: window))
        let quit = try #require(await probe.button(TermsText.quit(), in: window))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let acceptShare = try tintedShare(of: accept, in: window)
        let quitShare = try tintedShare(of: quit, in: window)
        #expect(acceptShare >= Self.filledShare, "Accept is drawn with the accent fill (\(acceptShare))")
        #expect(quitShare <= Self.plainShare, "Quit Kite stays a plain button (\(quitShare))")
        window.close()
    }
}
