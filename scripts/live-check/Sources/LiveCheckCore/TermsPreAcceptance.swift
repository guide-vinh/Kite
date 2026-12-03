import Foundation

/// The launch arguments that pre-accept Kite's Terms & Conditions for one launch of the copy (TERMS), so no check waits
/// on the launch dialog: the app's `terms.acceptedVersion` setting (`AppSettings.acceptedTermsVersion`) in the argument
/// domain, as the app's settings store reads it (JSON data; `-key <hex>` is an old-style plist data literal). Never a
/// defaults write. A check of the dialog itself launches without them.
public enum TermsPreAcceptance {
    /// The app's settings key.
    public static let key = "terms.acceptedVersion"
    /// Every terms version up to this one counts as accepted, so a later bump of the app's version needs no change
    /// here.
    public static let acceptedVersion = 1_000_000

    public static var arguments: [String] {
        ["-" + key, "<" + Data(String(acceptedVersion).utf8).map { String(format: "%02x", $0) }.joined() + ">"]
    }
}
