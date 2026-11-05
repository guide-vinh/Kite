import Foundation
import Testing

/// No committed session fixture (decoded `.termrec` output and header, `.sequences.txt`) contains a user path, the
/// developer's home directory, user name or host name, or an e-mail address outside `example.invalid`.
@Suite("Session fixture privacy")
struct SessionFixturePrivacyTests {
    private static let allowedMailDomain = "example.invalid"

    /// Every fixture text to scan: (file name, bytes).
    private static func fixtureContents() throws -> [(String, [UInt8])] {
        var contents: [(String, [UInt8])] = []
        for name in SessionFixtures.recordingNames() {
            let recording = try SessionFixtures.loadRecording(named: name)
            let header = [recording.program, recording.version, recording.recordedDate].joined(separator: "\n")
            contents.append(("\(name).termrec", recording.outputBytes + Array(header.utf8)))
        }
        for fileName in SessionFixtures.inventoryFileNames() {
            let data = try Data(contentsOf: SessionFixtures.directory.appending(path: fileName))
            contents.append((fileName, Array(data)))
        }
        return contents
    }

    /// The forbidden strings of this machine: the user name, each word of the full user name and the host name (full
    /// and `gethostname` short), each only when long enough to be meaningful.
    private static var forbidden: [String] {
        let fullNameWords = NSFullUserName().split(separator: " ").map(String.init)
        let hostNames = [ProcessInfo.processInfo.hostName, RecordingSecrets.shortHostName()].compactMap(\.self)
        let names = ([NSUserName()] + fullNameWords + hostNames)
            .filter { $0.utf8.count >= RecordingLimits.minimumSecretLength }
        return TermRecordingScrubber.forbiddenFragments + [NSHomeDirectory()] + names
    }

    @Test func fixturesExist() throws {
        #expect(try !Self.fixtureContents().isEmpty)
    }

    @Test func noUserPathUserNameOrHostName() throws {
        for (file, bytes) in try Self.fixtureContents() {
            for secret in Self.forbidden {
                // The value is not printed: it is the developer's own data.
                #expect(!ByteSearch.contains(Array(secret.utf8), in: bytes), "\(file) contains a forbidden string")
            }
        }
    }

    @Test func onlyExampleInvalidMailAddresses() throws {
        for (file, bytes) in try Self.fixtureContents() {
            let domains = MailAddressScanner.domains(in: bytes)
            #expect(domains.allSatisfy { $0 == Self.allowedMailDomain }, "\(file) contains a foreign e-mail address")
        }
    }

    @Test func mailScannerFindsAddresses() {
        let bytes = Array("x kite@example.invalid, \u{1B}[1mbob.k+1@mail.example.com\u{1B}[m @ a@b".utf8)
        #expect(MailAddressScanner.domains(in: bytes) == ["example.invalid", "mail.example.com"])
    }
}
