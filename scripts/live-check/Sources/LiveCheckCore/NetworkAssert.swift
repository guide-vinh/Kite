import Foundation

/// Brief LC2-p5 item 2: any internet socket of the copy's process tree fails the whole run at once (exit
/// `RunExitStatus.networkUsed`), naming each remote host:port. An unreadable sample is no violation (it is recorded as
/// a network finding). This holds for check Y too: its external-link Cancel path is allowed only without a socket.
public enum NetworkAssert {
    public static let reasonPrefix = "network used by the copy's process tree: "

    /// `nil` when the sample holds no socket.
    public static func violation(_ reading: NetworkReading) -> String? {
        guard reading.hasSockets else { return nil }
        return reasonPrefix + reading.sockets.map(\.summary).joined(separator: "; ")
    }
}
