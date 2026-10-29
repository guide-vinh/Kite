/// One undebounced file system event as reported by FSEvents (a real, symlink-resolved path).
struct RawFileEvent: Sendable, Equatable {
    let path: String
    let flags: RawFileEventFlags

    init(path: String, flags: RawFileEventFlags = []) {
        self.path = path
        self.flags = flags
    }
}
