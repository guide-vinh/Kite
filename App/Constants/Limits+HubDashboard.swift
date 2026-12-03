/// Limits of the Coordinator dashboard (HUBV2).
extension Limits {
    /// The largest hub file (`projects.md`, `ledger.md`, a `STATUS.md`) the dashboard reads; a larger one shows a
    /// one-line reason instead.
    static let hubDashboardMaxFileBytes = 256 * 1024
    /// The most projects of `projects.md` whose `STATUS.md` is read and watched.
    static let hubDashboardMaxProjects = 40
}
