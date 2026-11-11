import Darwin
import Foundation

/// The shell's current folder (`proc_pidinfo` with `PROC_PIDVNODEPATHINFO`), read for both engines: zsh often never
/// reports it through OSC 7. The path is never logged.
public extension LibprocForegroundProcessInspector {
    /// `@concurrent`: the system call runs on the global concurrent executor, never on the caller's actor.
    @concurrent
    func workingDirectory(shellPID: Int32) async -> URL? {
        Self.workingDirectoryPath(of: shellPID).map { URL(filePath: $0, directoryHint: .isDirectory) }
    }
}

extension LibprocForegroundProcessInspector {
    /// The current folder of `pid` as an absolute path, or `nil` when it cannot be read (no such process, another
    /// user's process, or an empty answer).
    static func workingDirectoryPath(of pid: pid_t) -> String? {
        guard pid > 0 else {
            return nil
        }
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else {
            return nil
        }
        let path = withUnsafeBytes(of: &info.pvi_cdir.vip_path) { buffer in
            String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        }
        return path.hasPrefix("/") ? path : nil
    }
}
