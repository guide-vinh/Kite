import Foundation
import TerminalKit

extension TerminalProgramIdentity {
    /// The terminal's `TERM_PROGRAM` and `TERM_PROGRAM_VERSION` from `bundle`'s own Info.plist (step 50 A10): its
    /// unlocalized bundle name (`CFBundleName`, "Kite") and short version (`CFBundleShortVersionString`); `nil` when
    /// the bundle has no name (the shells then get neither variable).
    init?(bundle: Bundle) {
        let info = bundle.infoDictionary ?? [:]
        guard let name = info[kCFBundleNameKey as String] as? String, !name.isEmpty else {
            return nil
        }
        self.init(name: name, version: info[Self.shortVersionKey] as? String ?? "")
    }

    private static let shortVersionKey = "CFBundleShortVersionString"
}
