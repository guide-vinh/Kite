import Foundation
import Testing

struct BundleConfigurationTests {
    @Test func hostAppHasBundleIdentifier() throws {
        let identifier = try #require(Bundle.main.bundleIdentifier)
        #expect(identifier == "com.kite.app")
    }

    @Test func hostAppShipsVietnameseLocalization() {
        #expect(Bundle.main.localizations.contains("vi"))
    }
}
