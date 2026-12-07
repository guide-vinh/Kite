/// Named sizes used by ProcessKit.
public enum ProcessKitLimits {
    /// Bytes asked for per read while draining a pipe that has an output limit. 64 KiB is the macOS pipe buffer size,
    /// so one read takes what the child could write without blocking; the limit check runs between reads.
    public static let outputReadChunkBytes = 64 * 1024
    /// Distinct problems listed per build output; more are only counted (`BuildProblemReport.omittedCount`).
    public static let maxBuildProblems = 500
    /// Output lines longer than this many UTF-8 bytes are skipped by the problem parser: 16 KiB holds the longest
    /// real diagnostics (Swift generic type errors) while keeping one line's scan bounded.
    public static let buildOutputMaxLineBytes = 16 * 1024
    /// The problem parser reads at most this many UTF-8 bytes of output; whole lines past it are not parsed.
    public static let buildOutputMaxBytes = 16 * 1024 * 1024
    /// The first tail of an AI session transcript read for its facts (step 52): 256 KiB held 15 assistant lines of a
    /// real session (S52 research).
    public static let agentTranscriptInitialTailBytes = 256 * 1024
    /// The tail doubles until it holds an assistant usage line, up to this cap; a transcript can reach 313 MB.
    public static let agentTranscriptMaxTailBytes = 4 * 1024 * 1024
    /// A Claude Code pid file is under 1 KiB; a bigger one is not read.
    public static let agentPidFileMaxBytes = 64 * 1024
    /// The model catalog file is read whole only up to this size.
    public static let agentModelCatalogMaxBytes = 8 * 1024 * 1024
    /// At most this many entries of the model catalog folder are looked at (it holds one file or a few).
    public static let agentModelCatalogFilesListed = 64
    /// Claude Code stores a longer encoded project folder name shortened with its own hash; Kite then searches.
    public static let claudeProjectFolderNameMaxLength = 200
    /// At most this many project folders are looked at when the transcript is searched by its file name.
    public static let claudeProjectFoldersSearched = 10000
    /// The Codex `session_meta` line must end within this many bytes from the start of a rollout file.
    public static let codexSessionMetaMaxBytes = 1024 * 1024
    /// Codex date folders looked at before the process start's day (a session near midnight, time zones).
    public static let codexDayFoldersBeforeStart = 1
    /// Codex date folders looked at after the process start's day (a long-running Codex starting a new session).
    public static let codexDayFoldersAfterStart = 3
    /// At most this many rollout files are looked at per date folder.
    public static let codexRolloutsPerDayFolder = 500
    /// Files whose facts the reader keeps per kind (transcripts, rollout heads); the cache is emptied past this.
    public static let agentFactsCacheEntries = 256
    /// Longest session id used as a file name (a uuid has 36 characters).
    public static let agentSessionIDMaxLength = 128
    /// The largest `KERN_PROCARGS2` buffer read for a process's `CLAUDE_CONFIG_DIR` (`kern.argmax` is 1 MiB today).
    public static let processArgumentsMaxBytes = 4 * 1024 * 1024
    /// Codex date folders looked at for its account usage, the weekly window and a day on each side for time zones.
    public static let codexUsageDayFolders = 10
    /// At most this many of the newest rollouts are looked at for the account usage (not every rollout has it).
    public static let codexUsageRollouts = 24
    /// The most of a rollout's end read for its last usage report.
    public static let codexUsageMaxTailBytes = 1024 * 1024
    /// Days after which a usage record file is deleted: every window in it is over.
    public static let usageRecordDays = 8
    /// The most output read of `claude --version`, and of the shell's alias and function for `claude`.
    public static let claudeVersionOutputBytes = 4096
    public static let claudeDefinitionOutputBytes = 1024 * 1024
}
