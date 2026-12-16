import CoreKit
import Foundation

/// Where the terminal panels get their agent tabs' facts from (step 52, FR-TERM-89), and whether anything wants them:
/// the probe round asks the reader only while `isWanted()` holds (the menu bar is shown). Set once by the composition
/// root on the registry (`AppEnvironment+MenuBarSessions`); no reader is a singleton.
@MainActor
struct TerminalAgentFactsFeed {
    let reader: any AgentSessionFactsReading
    /// Reads each Claude agent's `--remote-control` and `--add-dir` from its process (RCRESUME); none in tests.
    let launchOptions: any AgentLaunchOptionsReading
    let isWanted: @MainActor () -> Bool
    /// The wall clock the tool's dates (a process start) are measured against; replaced in tests.
    let wallClock: @MainActor () -> Date

    init(
        reader: any AgentSessionFactsReading,
        launchOptions: any AgentLaunchOptionsReading = NoAgentLaunchOptionsReader(),
        wallClock: @escaping @MainActor () -> Date = { Date() },
        isWanted: @escaping @MainActor () -> Bool
    ) {
        self.reader = reader
        self.launchOptions = launchOptions
        self.wallClock = wallClock
        self.isWanted = isWanted
    }
}
