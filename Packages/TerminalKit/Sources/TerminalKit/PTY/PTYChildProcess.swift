import Darwin

/// A child started on a PTY: the master the caller now owns, and the child's PID.
///
/// The child is a session leader and its own process-group leader (`pid == pgid == sid`), with the PTY slave as its
/// controlling terminal. The caller must close the master and reap the PID (`waitpid` / `ChildProcessReaper`).
struct PTYChildProcess: Sendable {
    let master: PTYMasterDevice
    let pid: pid_t
}
