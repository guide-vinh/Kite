import Darwin
import Dispatch
import Foundation

/// Watches one file with a dispatch file-system source (kqueue: cheaper than FSEvents for one file, design §4): its
/// growth, writes, attribute changes (truncation), deletion and renaming. The descriptor is opened for events only
/// and closed when the watch is cancelled.
final class ChatFileWatcher {
    enum Change: Sendable {
        /// The file grew or was written to.
        case modified
        /// The file was deleted, renamed or revoked.
        case removed
    }

    private let source: any DispatchSourceFileSystemObject

    /// Nil when the file cannot be opened for events.
    init?(_ url: URL, handler: @escaping @Sendable (Change) -> Void) {
        let descriptor = Darwin.open(url.path(percentEncoded: false), O_EVTONLY | O_CLOEXEC)
        guard descriptor >= 0 else {
            return nil
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.extend, .write, .attrib, .delete, .rename, .revoke],
            queue: .global(qos: .utility)
        )
        source.setEventHandler { [weak source] in
            guard let events = source?.data else {
                return
            }
            let removed: DispatchSource.FileSystemEvent = [.delete, .rename, .revoke]
            handler(events.isDisjoint(with: removed) ? .modified : .removed)
        }
        source.setCancelHandler {
            Darwin.close(descriptor)
        }
        self.source = source
        source.resume()
    }

    func cancel() {
        source.cancel()
    }

    deinit {
        source.cancel()
    }
}
