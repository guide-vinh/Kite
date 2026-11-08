import Foundation

/// The app's version and build, read from the bundle (`CFBundleShortVersionString`, `CFBundleVersion`), shown under
/// the Welcome tagline.
struct AppVersion: Sendable, Equatable {
    let version: String
    let build: String

    /// `nil` when the bundle has no version (e.g. a test host without one).
    init?(bundle: Bundle) {
        guard let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              !version.isEmpty
        else {
            return nil
        }
        let build = bundle.object(forInfoDictionaryKey: kCFBundleVersionKey as String) as? String
        self.init(version: version, build: build ?? "")
    }

    init(version: String, build: String) {
        self.version = version
        self.build = build
    }

    /// "Version 0.1.0 (Build 1)", or "Version 0.1.0" without a build, from `bundle`'s string tables.
    func displayText(bundle: Bundle = .main, locale: Locale = .current) -> String {
        if build.isEmpty {
            return String(localized: "welcome.version.short \(version)", bundle: bundle, locale: locale)
        }
        return String(localized: "welcome.version \(version) \(build)", bundle: bundle, locale: locale)
    }
}
