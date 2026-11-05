/// One `git push` typing run (restore form × FixRecommendBrowser) with its steps and the literal PTY bytes.
public struct IMEPushRun: Equatable, Sendable {
    public let restore: IMERestoreForm
    public let fixBrowser: Bool
    public let steps: [IMEStep]
    public let bytes: [UInt8]
}
