/// Lengths of the live-recording scrubber's token patterns (brief T16 B1).
enum LiveScrubLimits {
    /// `sk-…` keys count when the whole key (prefix included) is at least this long.
    static let secretKeyLength = 20
    /// Bytes after `sk-ant-` that make an Anthropic key.
    static let anthropicKeyBodyLength = 8
    /// Alphanumerics after `ghp_`, `gho_`, `ghu_`, `ghs_`, `ghr_`.
    static let gitHubTokenBodyLength = 36
    /// Bytes after `github_pat_`.
    static let gitHubFineGrainedBodyLength = 20
    /// Upper-case letters and digits after `AKIA`.
    static let awsAccessKeyBodyLength = 16
    /// Bytes after `xox?-`.
    static let slackTokenBodyLength = 10
    /// Bytes of a `Bearer` token.
    static let bearerTokenLength = 8
    /// The minimum length of a mixed run of the base64 alphabet.
    static let longRunLength = 40
    /// How far after `-----BEGIN ` the `PRIVATE KEY-----` of a PEM header may end.
    static let pemHeaderLength = 64
    /// Scrub passes until the result is stable (a placeholder may join two runs into a new long run).
    static let maximumPasses = 4
    /// Folder names replaced after each user-path prefix.
    static let userPathPrefixes: [(prefix: String, components: Int)] = [("/Users/", 1), ("/var/folders/", 2)]
}
