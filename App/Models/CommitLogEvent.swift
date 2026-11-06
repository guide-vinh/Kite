/// What the commit area logs. Fixed names with no payload, so git's output cannot reach the log.
enum CommitLogEvent: String, Sendable, Equatable {
    case committed = "Commit created"
    case commitFailed = "Commit failed"
    case identityCheckFailed = "The identity check failed"
    case lastCommitFailed = "Reading the last commit failed"
    case mergeMessageFailed = "Reading the merge message failed"
}
