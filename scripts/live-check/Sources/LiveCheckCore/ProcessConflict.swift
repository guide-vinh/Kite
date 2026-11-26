import Foundation

/// Why the harness refuses to address a process.
public enum ProcessConflict: Error, Sendable, Equatable, LocalizedError {
    case otherProcessWithExecutableName(pid: Int32, path: String)
    case otherProcessWithBundleID(pid: Int32, path: String)
    case addressedPIDNotRunning(pid: Int32)
    case addressedPIDIsProtected(pid: Int32)
    case addressedPIDWrongBundleID(pid: Int32, found: String?)
    case addressedPIDWrongPath(pid: Int32, found: String)

    public var errorDescription: String? {
        switch self {
        case let .otherProcessWithExecutableName(pid, path):
            "another process uses the copy's executable name: pid \(pid) at \(path)"
        case let .otherProcessWithBundleID(pid, path):
            "another process has the copy's bundle id: pid \(pid) at \(path)"
        case let .addressedPIDNotRunning(pid):
            "pid \(pid) is not running"
        case let .addressedPIDIsProtected(pid):
            "pid \(pid) is the user's Kite; refusing to address it"
        case let .addressedPIDWrongBundleID(pid, found):
            "pid \(pid) has bundle id \(found ?? "none"), not the copy's"
        case let .addressedPIDWrongPath(pid, found):
            "pid \(pid) runs \(found), not the copy's executable"
        }
    }
}
