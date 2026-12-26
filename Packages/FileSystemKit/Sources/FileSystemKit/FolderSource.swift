import Darwin
import Dispatch
import Foundation
import System

/// One folder's vnode source: tells when an entry of the folder is created, deleted or renamed, and when the folder
/// itself goes away. The descriptor is opened for events only and closed when the source is cancelled.
final class FolderSource {
    private static var goneEvents: DispatchSource.FileSystemEvent {
        [.delete, .rename, .revoke]
    }

    private let source: any DispatchSourceFileSystemObject

    /// Opens `folder` (this can block: never call it on the main thread). `onChange` runs on `queue`; its argument
    /// says whether the folder itself was deleted, renamed or unmounted, after which the source tells nothing useful.
    init(
        _ folder: URL, queue: DispatchQueue, onChange: @escaping @Sendable (_ isGone: Bool) -> Void
    ) throws(Errno) {
        let descriptor = Darwin.open(folder.path(percentEncoded: false), O_EVTONLY | O_CLOEXEC | O_DIRECTORY)
        guard descriptor >= 0 else {
            throw Errno(rawValue: errno)
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: Self.goneEvents.union(.write), queue: queue
        )
        source.setEventHandler { [weak source] in
            guard let events = source?.data else { return }
            onChange(!events.isDisjoint(with: Self.goneEvents))
        }
        source.setCancelHandler {
            Darwin.close(descriptor)
        }
        self.source = source
        source.activate()
    }

    deinit {
        source.cancel()
    }
}
