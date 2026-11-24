/// `render-diff`'s exit statuses.
enum ExitCode {
    static let clean: Int32 = 0
    static let differs: Int32 = 1
    static let failure: Int32 = 2
}
