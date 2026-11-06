/// One prefixed token pattern of the live-recording scrubber: a literal prefix at a word start, then a body of one
/// byte class (brief T16 B1).
struct LiveScrubTokenRule: Sendable {
    let prefix: [UInt8]
    let pattern: LiveScrubPattern
    let isBodyByte: @Sendable (UInt8) -> Bool
    let minimumBody: Int
    /// The body is cut after this many bytes (`nil`: the whole run of body bytes).
    let maximumBody: Int?
    /// True when the prefix is part of the secret and replaced too; false keeps it (`Bearer `).
    let replacesPrefix: Bool

    /// Every rule, most specific first (`sk-ant-` before `sk-`).
    static let all: [LiveScrubTokenRule] = [
        rule("sk-ant-", .anthropicKey, LiveScrubBytes.isKeyByte, LiveScrubLimits.anthropicKeyBodyLength),
        rule("sk-", .secretKey, LiveScrubBytes.isKeyByte, LiveScrubLimits.secretKeyLength - "sk-".utf8.count),
        rule(
            "github_pat_", .gitHubFineGrainedToken, LiveScrubBytes.isWordByte,
            LiveScrubLimits.gitHubFineGrainedBodyLength
        ),
        rule(
            "AKIA", .awsAccessKey, LiveScrubBytes.isUpperOrDigit, LiveScrubLimits.awsAccessKeyBodyLength,
            maximum: LiveScrubLimits.awsAccessKeyBodyLength
        ),
        LiveScrubTokenRule(
            prefix: Array("Bearer ".utf8), pattern: .bearerToken, isBodyByte: LiveScrubBytes.isBearerByte,
            minimumBody: LiveScrubLimits.bearerTokenLength, maximumBody: nil, replacesPrefix: false
        ),
    ] + "pousr".map {
        rule("gh\($0)_", .gitHubToken, LiveScrubBytes.isAlphanumeric, LiveScrubLimits.gitHubTokenBodyLength)
    } + "abprs".map {
        rule("xox\($0)-", .slackToken, LiveScrubBytes.isSlackByte, LiveScrubLimits.slackTokenBodyLength)
    }

    private static func rule(
        _ prefix: String,
        _ pattern: LiveScrubPattern,
        _ isBodyByte: @escaping @Sendable (UInt8) -> Bool,
        _ minimumBody: Int,
        maximum: Int? = nil
    ) -> LiveScrubTokenRule {
        LiveScrubTokenRule(
            prefix: Array(prefix.utf8), pattern: pattern, isBodyByte: isBodyByte,
            minimumBody: minimumBody, maximumBody: maximum, replacesPrefix: true
        )
    }

    /// The match of this rule at `offset` (the prefix starts there), or `nil`.
    func match(in bytes: [UInt8], at offset: Int, mask: ControlSequenceMask) -> LiveScrubMatch? {
        guard ByteSearch.matches(prefix, in: bytes, at: offset) else {
            return nil
        }
        let bodyStart = offset + prefix.count
        var end = bodyStart
        let limit = maximumBody.map { min(bytes.count, bodyStart + $0) } ?? bytes.count
        while end < limit, !mask.isMarked(end), isBodyByte(bytes[end]) {
            end += 1
        }
        guard end - bodyStart >= minimumBody else {
            return nil
        }
        return LiveScrubMatch(range: (replacesPrefix ? offset : bodyStart) ..< end, pattern: pattern)
    }
}
