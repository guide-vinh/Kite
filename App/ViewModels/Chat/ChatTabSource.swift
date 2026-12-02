import CoreKit
import Foundation

/// The terminal tab a Chat view shows (CHATVIEW): how to ask for its agent process (the existing per-tab chain,
/// `AgentProcessReporting`) and its working folder (for links and relative paths).
struct ChatTabSource {
    let agentProcess: @MainActor () async -> AgentProcessIdentity?
    let workingFolder: @MainActor () async -> URL?
}
