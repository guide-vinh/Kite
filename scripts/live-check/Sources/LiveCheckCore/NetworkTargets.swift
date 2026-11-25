import Foundation

/// The processes the network watch samples (brief LC2-p1 item 6): the copy's PID and every process below it (tab
/// shells, stubs, anything a tab starts), from `ps -axo pid=,ppid=,args=`; and the `lsof` arguments for them.
public enum NetworkTargets {
    /// `root` first, then its descendants in ascending PID order, without duplicates.
    public static func pids(root: Int32, psOutput: String) -> [Int32] {
        let below = V1ProcessTree(psOutput: psOutput).descendants(of: root).map(\.pid)
        return [root] + Set(below).subtracting([root]).sorted()
    }

    /// `-nP -a -p <pid,pid,…> -i`: internet sockets of those processes only.
    public static func lsofArguments(pids: [Int32]) -> [String] {
        ["-nP", "-a", "-p", pids.map(String.init).joined(separator: ","), "-i"]
    }
}
