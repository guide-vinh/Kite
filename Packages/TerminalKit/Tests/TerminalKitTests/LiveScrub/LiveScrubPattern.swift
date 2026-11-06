/// What a live-recording scrubber match is (brief T16 B1). The raw value names the pattern in errors and reports; it
/// never carries the matched text.
enum LiveScrubPattern: String, Sendable, CaseIterable {
    /// A given secret: account name, full name or one of its words, host name, home path, an extra secret.
    case secret
    case mailAddress = "mail address"
    /// The folder name after `/Users/`, or the two folder names after `/var/folders/`.
    case userPath = "user path"
    case anthropicKey = "sk-ant key"
    case secretKey = "sk key"
    case gitHubToken = "GitHub token"
    case gitHubFineGrainedToken = "github_pat token"
    case awsAccessKey = "AWS access key"
    case slackToken = "Slack token"
    case bearerToken = "Bearer token"
    case privateKey = "PEM private key"
    /// A run of at least `LiveScrubLimits.longRunLength` base64-alphabet bytes with upper case, lower case and a digit.
    case longRun = "long mixed run"
}
