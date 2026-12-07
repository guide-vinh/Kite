import Foundation

/// The folder of usage records: one small JSON file per Claude Code process, named by its pid, so sessions never write
/// each other's file. A write goes to a temporary file that is renamed into place: a reader sees the old or the new
/// record, never a part of one.
public struct UsageRecordFolder: Sendable {
    static let fileExtension = "json"
    private static let maxFileBytes = 4096
    private static let fileMode: mode_t = 0o600

    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// Merges `limits` into the record of `process`. Returns whether the record is stored; nothing is reported further
    /// (a failed write must not touch the status line).
    @discardableResult
    func record(_ limits: StatusLineInput.RateLimits, process: Int32, now: Date) -> Bool {
        let file = url.appending(path: "\(process).\(Self.fileExtension)")
        let stored = Self.read(file)
        let next = (stored ?? UsageRecord()).updated(with: limits, now: now)
        guard next != stored else {
            return true
        }
        guard next != UsageRecord() else {
            return false // No window yet: no file.
        }
        // `try?`: encoding three numbers cannot fail; a failure only means this run records nothing.
        guard let data = try? JSONEncoder().encode(next) else {
            return false
        }
        return write(data, to: file)
    }

    /// Every readable record, by the pid of the Claude Code process that reported it.
    public func records() -> [Int32: UsageRecord] {
        var records: [Int32: UsageRecord] = [:]
        for file in files() {
            if let process = Int32(file.deletingPathExtension().lastPathComponent) {
                records[process] = Self.read(file)
            }
        }
        return records
    }

    /// Deletes the records not written since `date` (their windows are over; the processes may be gone).
    public func removeFiles(olderThan date: Date) {
        for file in entries() where Self.modificationDate(file).map({ $0 < date }) ?? false {
            unlink(file.path(percentEncoded: false)) // A file that stays is ignored by its reset times.
        }
    }

    static func read(_ file: URL) -> UsageRecord? {
        // `try?`: a missing, unreadable or foreign file is no record.
        guard let data = try? Data(contentsOf: file), data.count <= maxFileBytes else {
            return nil
        }
        return try? JSONDecoder().decode(UsageRecord.self, from: data)
    }

    private func files() -> [URL] {
        entries().filter { $0.pathExtension == Self.fileExtension }
    }

    private func entries() -> [URL] {
        // `try?`: no folder yet means no records.
        (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
    }

    private static func modificationDate(_ file: URL) -> Date? {
        var info = stat()
        guard lstat(file.path(percentEncoded: false), &info) == 0 else {
            return nil
        }
        return Date(timeIntervalSince1970: TimeInterval(info.st_mtimespec.tv_sec))
    }

    private func write(_ data: Data, to file: URL) -> Bool {
        let temporary = url.appending(path: ".\(getpid()).tmp").path(percentEncoded: false)
        let descriptor = open(temporary, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, Self.fileMode)
        guard descriptor >= 0 else {
            return false
        }
        let written = data.withUnsafeBytes { Darwin.write(descriptor, $0.baseAddress, $0.count) }
        close(descriptor)
        guard written == data.count, rename(temporary, file.path(percentEncoded: false)) == 0 else {
            unlink(temporary)
            return false
        }
        return true
    }
}
