import AppKit
import CoreKit

/// The composition root's Terms & Conditions (TERMS): asked at launch outside tests, quitting through `NSApp`.
extension AppEnvironment {
    /// The read-only terms window's scene id (Kite → Terms & Conditions…).
    static let termsWindowID = "terms"

    static func terms(store: any SettingsStore, isUnderTest: Bool) -> TermsViewModel {
        TermsViewModel(.init(store: store, isRequired: !isUnderTest, quit: { NSApp.terminate(nil) }))
    }
}
