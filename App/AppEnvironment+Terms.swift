import AppKit
import CoreKit

/// The composition root's Terms & Conditions (TERMS): asked at launch outside tests, quitting through `NSApp`.
extension AppEnvironment {
    /// The read-only terms window's scene id (Kite → Terms & Conditions…).
    static let termsWindowID = "terms"

    static func terms(store: any SettingsStore, isUnderTest: Bool) -> TermsViewModel {
        TermsViewModel(.init(store: store, isRequired: !isUnderTest, quit: { NSApp.terminate(nil) }))
    }

    /// Project opens wait for the terms: held by `router` while they are not accepted, opened after Accept, forgotten
    /// on Quit Kite.
    static func holdOpens(of router: ProjectWindowRouter, until terms: TermsViewModel) {
        router.isOpenAllowed = { [weak terms] in terms?.isAccepted ?? true }
        terms.onAccept = { [weak router] in router?.releaseHeldOpens() }
        terms.onQuit = { [weak router] in router?.discardHeldOpens() }
    }
}
