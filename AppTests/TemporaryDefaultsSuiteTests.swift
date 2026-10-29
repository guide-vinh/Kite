import Foundation
import Testing

@Suite("TemporaryDefaultsSuite")
struct TemporaryDefaultsSuiteTests {
    /// Key and value written through the suite in the round-trip test.
    private static let key = "roundTripKey"
    private static let value = "roundTripValue"

    @Test("Suite name is an absolute plist path inside the temporary directory")
    func nameIsInsideTemporaryDirectory() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let temporary = FileManager.default.temporaryDirectory.path(percentEncoded: false)
        #expect((suite.name as NSString).isAbsolutePath)
        #expect(suite.name.hasPrefix(temporary))
        #expect(suite.name.contains(TemporaryDefaultsSuite.directoryPrefix))
        #expect(FileManager.default.fileExists(atPath: suite.directory.path(percentEncoded: false)))
    }

    @Test("Values round-trip and remove() deletes the temporary directory")
    func removeDeletesDirectory() throws {
        let suite = try TemporaryDefaultsSuite()
        suite.defaults.set(Self.value, forKey: Self.key)
        #expect(suite.defaults.string(forKey: Self.key) == Self.value)
        suite.remove()
        #expect(!FileManager.default.fileExists(atPath: suite.directory.path(percentEncoded: false)))
    }
}
