/// Limits of the Run segment (step 47).
extension Limits {
    /// Lines of a run tab's output Read Output parses (FR-RUN-07): the newest ones, enough for a long build log.
    static let problemScanLines = 5000
    /// Bytes of a run tab's output Read Output parses, 1 MiB of UTF-8 text: the newest lines that fit.
    static let problemScanBytes = 1024 * 1024
}
