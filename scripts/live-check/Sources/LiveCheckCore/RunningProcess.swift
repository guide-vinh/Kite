import Foundation

/// One entry of a running-process snapshot.
public struct RunningProcess: Sendable, Equatable {
    public let pid: Int32
    public let executablePath: String
    public let bundleID: String?

    public init(pid: Int32, executablePath: String, bundleID: String?) {
        self.pid = pid
        self.executablePath = executablePath
        self.bundleID = bundleID
    }

    public var executableName: String {
        (executablePath as NSString).lastPathComponent
    }
}
