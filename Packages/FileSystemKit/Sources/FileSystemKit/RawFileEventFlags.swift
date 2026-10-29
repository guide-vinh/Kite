import CoreServices

/// The FSEvents flags FileSystemKit cares about, independent of CoreServices constants.
struct RawFileEventFlags: OptionSet, Sendable, Hashable {
    let rawValue: UInt32

    static let mustScanSubDirs = RawFileEventFlags(rawValue: 1 << 0)
    static let userDropped = RawFileEventFlags(rawValue: 1 << 1)
    static let kernelDropped = RawFileEventFlags(rawValue: 1 << 2)
    static let rootChanged = RawFileEventFlags(rawValue: 1 << 3)

    /// Flags that mean the tree must be rescanned instead of refreshing single directories.
    static let rescanFlags: RawFileEventFlags = [.mustScanSubDirs, .userDropped, .kernelDropped, .rootChanged]

    private static let fsEventsMapping: [(FSEventStreamEventFlags, RawFileEventFlags)] = [
        (FSEventStreamEventFlags(kFSEventStreamEventFlagMustScanSubDirs), .mustScanSubDirs),
        (FSEventStreamEventFlags(kFSEventStreamEventFlagUserDropped), .userDropped),
        (FSEventStreamEventFlags(kFSEventStreamEventFlagKernelDropped), .kernelDropped),
        (FSEventStreamEventFlags(kFSEventStreamEventFlagRootChanged), .rootChanged),
    ]

    init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    /// Maps the flags of one FSEvents event.
    init(fsEventFlags: FSEventStreamEventFlags) {
        var flags: RawFileEventFlags = []
        for (fsFlag, flag) in Self.fsEventsMapping where fsEventFlags & fsFlag != 0 {
            flags.insert(flag)
        }
        self = flags
    }
}
