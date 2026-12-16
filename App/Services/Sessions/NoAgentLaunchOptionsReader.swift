import CoreKit
import Foundation

/// The launch options reader under tests and renders (RCRESUME), in place of ProcessKit's
/// `SysctlAgentLaunchOptionsReader`, so no test reads another process's arguments (CLAUDE.md §8): it knows nothing and
/// says so (`nil`). A resumed session then types the plain `claude --resume <id>`.
struct NoAgentLaunchOptionsReader: AgentLaunchOptionsReading {
    func launchOptions(of _: AgentProcessIdentity, workingDirectory _: URL?) async -> AgentLaunchOptions? {
        nil
    }
}
