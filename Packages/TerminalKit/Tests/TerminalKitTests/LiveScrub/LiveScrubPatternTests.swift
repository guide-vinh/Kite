import Testing

/// Every pattern of the live-recording scrubber (brief T16 B1) on synthetic text with the fake identity.
@Suite("Live scrub patterns")
struct LiveScrubPatternTests {
    private static let scrubber = LiveRecordingScrubber(secrets: FakeSecrets.identity)

    private static func scrubbed(_ text: String) -> String {
        let bytes = Array(text.utf8)
        return String(
            decoding: LiveScrubRewriter.rewrite(bytes, matches: scrubber.finder.matches(in: bytes)),
            as: UTF8.self
        )
    }

    private static func placeholders(_ count: Int) -> String {
        String(repeating: "x", count: count)
    }

    @Test(arguments: [
        FakeSecrets.anthropicKey, FakeSecrets.secretKey, FakeSecrets.gitHubToken, FakeSecrets.gitHubFineGrainedToken,
        FakeSecrets.awsAccessKey, FakeSecrets.slackToken, FakeSecrets.longRun, FakeSecrets.mailAddress,
    ])
    func tokenIsReplacedWhole(token: String) {
        #expect(Self.scrubbed("key: \(token) done") == "key: \(Self.placeholders(token.utf8.count)) done")
    }

    @Test func bearerKeepsTheWordAndReplacesTheToken() {
        let text = "Authorization: Bearer \(FakeSecrets.bearerToken)\r\n"
        let expected = "Authorization: Bearer \(Self.placeholders(FakeSecrets.bearerToken.utf8.count))\r\n"
        #expect(Self.scrubbed(text) == expected)
    }

    @Test func givenSecretsAreReplacedWithTheSameLength() {
        let text = "Jane Example on jane-mac.example.com as jane"
        #expect(Self.scrubbed(text) == "\(Self.placeholders(12)) on \(Self.placeholders(20)) as xxxx")
    }

    @Test func homeFolderOfTheIdentityIsReplacedWhole() {
        #expect(Self.scrubbed("cd /Users/jane/src") == "cd \(Self.placeholders(11))/src")
    }

    @Test func otherUserFoldersKeepThePrefix() {
        let pathsOnly = LiveRecordingScrubber(secrets: []).finder
        let bytes = Array("ls /Users/jane.k/src /Users/".utf8)
        let scrubbed = LiveScrubRewriter.rewrite(bytes, matches: pathsOnly.matches(in: bytes))
        #expect(String(decoding: scrubbed, as: UTF8.self) == "ls /Users/xxxxxx/src /Users/")
        #expect(Self.scrubbed("/private/var/folders/ab/cd12_x/T/tmp") == "/private/var/folders/xx/xxxxxx/T/tmp")
    }

    @Test func privateKeyBodyIsReplacedAndLineBreaksStay() {
        let scrubbed = Self.scrubbed(FakeSecrets.privateKey)
        let marker = "PRIV" + "ATE KEY-----"
        let expected = "-----BEGIN " + marker + "\r\n" + Self.placeholders(32) + "\r\n" + Self.placeholders(7) + "\r\n"
            + "-----END " + marker + "\r\n"
        #expect(scrubbed == expected)
    }

    @Test func plainHexAndShortRunsAreKept() {
        let text = "commit \(FakeSecrets.gitHash) task-runner sk-short ghp_short Bearer x"
        #expect(Self.scrubbed(text) == text)
    }

    @Test func tokenPrefixInsideAWordIsNotAToken() {
        let text = "mask-" + String(repeating: "a", count: 30)
        #expect(Self.scrubbed(text) == text)
    }

    @Test func secretsShorterThanTheMinimumAreIgnored() {
        let scrubber = LiveRecordingScrubber(secrets: ["ab", "", "Jo"])
        #expect(scrubber.finder.secrets.isEmpty)
    }

    @Test func patternsNeverEatTheFinalByteOfASequence() {
        let text = "\u{1B}[1m\(FakeSecrets.longRun)\u{1B}[0m\u{1B}[4mjane.doe@example.com\u{1B}[m"
        let expected = "\u{1B}[1m\(Self.placeholders(44))\u{1B}[0m\u{1B}[4m\(Self.placeholders(20))\u{1B}[m"
        #expect(Self.scrubbed(text) == expected)
    }

    @Test func tokensInsideAnOSCPayloadAreReplaced() {
        let text = "\u{1B}]8;;https://example.com/?t=\(FakeSecrets.gitHubToken)\u{1B}\\link\u{1B}]8;;\u{1B}\\"
        let scrubbed = Self.scrubbed(text)
        #expect(!scrubbed.contains(FakeSecrets.gitHubToken))
        #expect(RecordingStructure.signature(of: Array(scrubbed.utf8)) == RecordingStructure
            .signature(of: Array(text.utf8)))
    }

    @Test func extraSecretsFileSkipsCommentsAndBlankLines() {
        let text = "# local secrets\r\n  Project Falcon  \n\n\tTEAL-1234\n#x\n"
        #expect(ExtraSecretsFile.secrets(fromText: text) == ["Project Falcon", "TEAL-1234"])
    }
}
