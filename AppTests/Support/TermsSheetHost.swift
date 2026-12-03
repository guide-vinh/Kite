import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// A key window showing the launch dialog (`TermsLaunchDialog`) of terms that need accepting, with a quit recorder.
@MainActor
struct TermsSheetHost {
    @MainActor
    final class Quits {
        var count = 0
    }

    let store = FakeSettingsStore()
    let quits = Quits()
    let probe = SheetProbe()
    let terms: TermsViewModel
    let window: NSWindow

    init(appearance: NSAppearance.Name = .aqua, palette: Palette = Palette(theme: .kiteSky)) {
        LayoutElementCollector.enableAccessibility()
        let quits = quits
        let terms = TermsViewModel(.init(store: store, quit: { quits.count += 1 }))
        self.terms = terms
        window = SnapshotRenderer.window(
            with: ZStack {
                Color.clear
                TermsLaunchDialog(terms: terms)
            }
            .environment(\.palette, palette)
            .tint(palette.accent), // As the app's windows (`AppThemeModifier`).
            appearance: appearance
        )
        window.makeKeyAndOrderFront(nil)
    }

    func openSheet() async throws -> NSWindow {
        #expect(await Poll.until { window.attachedSheet != nil }, "the terms are up")
        let sheet = try #require(window.attachedSheet)
        sheet.makeKey()
        return sheet
    }

    func identifier(of element: Any?) -> String? {
        guard let object = element as? NSObject,
              object.responds(to: NSSelectorFromString("accessibilityIdentifier"))
        else {
            return nil
        }
        return object.value(forKey: "accessibilityIdentifier") as? String
    }
}
