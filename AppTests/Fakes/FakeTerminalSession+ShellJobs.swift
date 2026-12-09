import CoreKit
@testable import Kite

/// What closing the fake would end: its scripted foreground activity, else its scripted shell jobs.
extension FakeTerminalSession: ShellJobReporting {
    func closingActivity() async -> TerminalForegroundActivity {
        let foreground = await foregroundActivity()
        return foreground == .idle ? shellJobsResult : foreground
    }
}
