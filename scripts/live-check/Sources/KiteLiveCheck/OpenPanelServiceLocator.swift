import Darwin
import Foundation
import LiveCheckCore

/// Finds the copy's own instance of the open and save panel service (`OpenPanelServiceMatch`), read-only: the
/// process list (`proc_listallpids`), each executable path (`proc_pidpath`) and the responsible PID, from libsystem's
/// `responsibility_get_pid_responsible_for_pid` (looked up at run time; when it is missing nothing matches, so no
/// input goes to any service).
enum OpenPanelServiceLocator {
    private typealias ResponsibleFunction = @convention(c) (pid_t) -> pid_t

    /// The PID of the service instance the copy `copy` is responsible for, or `nil`.
    static func servicePID(forCopy copy: pid_t) -> pid_t? {
        allPIDs().first { isCopysService($0, copy: copy) }
    }

    /// `pid` is the copy's own open-panel service instance.
    static func isCopysService(_ pid: pid_t, copy: pid_t) -> Bool {
        OpenPanelServiceMatch.isCopysService(
            executablePath: executablePath(of: pid), responsiblePID: responsiblePID(of: pid), copyPID: copy
        )
    }

    private static func allPIDs() -> [pid_t] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + Limits.processListSlack)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard filled > 0 else { return [] }
        return pids.prefix(Int(filled)).filter { $0 > 0 }
    }

    private static func executablePath(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * Limits.pidPathBufferFactor)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    private static func responsiblePID(of pid: pid_t) -> pid_t? {
        guard let handle = dlopen(nil, RTLD_NOW) else { return nil }
        defer { dlclose(handle) }
        guard let symbol = dlsym(handle, "responsibility_get_pid_responsible_for_pid") else { return nil }
        let responsible = unsafeBitCast(symbol, to: ResponsibleFunction.self)(pid)
        return responsible > 0 ? responsible : nil
    }
}
