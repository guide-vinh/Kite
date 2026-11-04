/// One `git push` typing run (restore form × FixRecommendBrowser) with its steps and the literal PTY bytes.
struct IMEPushRun: Equatable, Sendable {
    let restore: IMERestoreForm
    let fixBrowser: Bool
    let steps: [IMEStep]
    let bytes: [UInt8]
}
