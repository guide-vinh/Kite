/// Fake identity and fake credentials for the scrubber tests (brief T16: Jane Example, jane@example.com, /Users/jane,
/// `sk-ant-FAKE…`). Each token is assembled at run time from parts, so the test sources never contain a string that a
/// credential scanner would report as a real key.
enum FakeSecrets {
    static let shortName = "jane"
    static let fullName = "Jane Example"
    static let hostName = "jane-mac.example.com"
    static let shortHostName = "jane-mac"
    static let home = "/Users/" + shortName

    /// The secret list a scrub of the fake identity gets (as `LiveRecordingSecrets` would collect it).
    static let identity = [shortName, fullName, "Jane", "Example", hostName, shortHostName, home]

    static let mailAddress = shortName + "@" + "example.com"
    static let anthropicKey = "sk-" + "ant-" + "FAKE" + zeros(24)
    static let secretKey = "sk-" + "FAKE" + zeros(20)
    static let gitHubToken = "gh" + "p_" + "FAKE" + zeros(32)
    static let gitHubFineGrainedToken = "github" + "_pat_" + "FAKE" + zeros(22)
    static let awsAccessKey = "AK" + "IA" + "FAKE" + zeros(12)
    static let slackToken = "xo" + "xb-" + "FAKE-" + zeros(10)
    static let bearerToken = "FAKE." + zeros(12)
    static let longRun = "FAKE" + String(repeating: "aZ09", count: 10)
    /// A plain lower-case hex run, like a git commit hash (kept by the scrubber).
    static let gitHash = String(repeating: "0123456789abcdef", count: 2) + "01234567"

    /// A PEM private key with a fake body, lines ending in CR LF.
    static var privateKey: String {
        let marker = "PRIV" + "ATE KEY-----"
        return "-----BEGIN " + marker + "\r\n" + "FAKE" + zeros(28) + "\r\n" + "FAKE/+=" + "\r\n"
            + "-----END " + marker + "\r\n"
    }

    private static func zeros(_ count: Int) -> String {
        String(repeating: "0", count: count)
    }
}
