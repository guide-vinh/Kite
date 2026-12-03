import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// TERMS, the launch dialog as a real sheet on a window (LIVE018): the sheet names Accept its default and Quit Kite its
/// cancel button for assistive apps; Return accepts (stores the version, the sheet goes, nothing quits); Esc quits
/// (nothing stored). The pixel check that Accept is drawn with the accent fill is `TermsDialogPixelTests`.
@MainActor
@Suite(.serialized)
struct TermsDialogHostedTests {
    private static let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])
    private static let returnKey = Shortcut(key: KeyEquivalent.return.character, modifiers: [])

    @Test func theSheetNamesAcceptItsDefaultAndQuitKiteItsCancelButton() async throws {
        let host = TermsSheetHost()
        let sheet = try await host.openSheet()
        #expect(
            await Poll.until { sheet.accessibilityDefaultButton() != nil && sheet.accessibilityCancelButton() != nil },
            "the sheet reports its default and cancel buttons"
        )
        #expect(host.identifier(of: sheet.accessibilityDefaultButton()) == TermsDialog.AccessibilityID.defaultButton)
        #expect(host.identifier(of: sheet.accessibilityCancelButton()) == TermsDialog.AccessibilityID.quit)
        let accept = await host.probe.button(TermsText.accept(), in: sheet)
        #expect(host.identifier(of: accept) == TermsDialog.AccessibilityID.defaultButton, "the default is Accept")
        host.window.close()
    }

    @Test func returnAccepts() async throws {
        let host = TermsSheetHost()
        let sheet = try await host.openSheet()
        _ = await host.probe.button(TermsText.accept(), in: sheet)
        try await host.probe.press(Self.returnKey, in: sheet)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "Return accepts and the sheet goes")
        #expect(host.store.value(for: AppSettings.acceptedTermsVersion) == TermsVersion.current)
        #expect(host.quits.count == 0, "Return does not quit")
        host.window.close()
    }

    @Test func escQuitsAndStoresNothing() async throws {
        let host = TermsSheetHost()
        let sheet = try await host.openSheet()
        _ = await host.probe.button(TermsText.quit(), in: sheet)
        try await host.probe.press(Self.escape, in: sheet)
        #expect(await Poll.until { host.quits.count == 1 }, "Esc quits")
        let accepted = AppSettings.acceptedTermsVersion
        #expect(host.store.value(for: accepted) == accepted.defaultValue)
        #expect(host.terms.needsAcceptance, "the terms still need accepting")
        host.window.close()
    }
}
