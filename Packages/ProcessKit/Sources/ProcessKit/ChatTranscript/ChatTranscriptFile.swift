import CoreKit
import Darwin
import Foundation

/// A transcript opened read-only with POSIX calls: its identity (inode) and size from the same descriptor, and
/// positioned reads. Closed by `close()`; never written. A transcript that is a symbolic link is not followed
/// (`O_NOFOLLOW`, read as `unreadable`): the locator checked the file inside its config folder, and a link put there
/// since could lead anywhere.
struct ChatTranscriptFile: ~Copyable {
    let url: URL
    let inode: UInt64
    let size: Int
    private let descriptor: Int32

    init(_ url: URL) throws(ChatTranscriptError) {
        self.url = url
        let descriptor = Darwin.open(url.path(percentEncoded: false), O_RDONLY | O_CLOEXEC | O_NOFOLLOW)
        guard descriptor >= 0 else {
            throw Self.error(errno, url)
        }
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG else {
            Darwin.close(descriptor)
            throw .unreadable(path: url.path(percentEncoded: false))
        }
        self.descriptor = descriptor
        inode = UInt64(info.st_ino)
        size = Int(info.st_size)
    }

    deinit {
        Darwin.close(descriptor)
    }

    /// The bytes `[offset, offset + count)`, fewer at the end of the file.
    func read(at offset: Int, count: Int) throws(ChatTranscriptError) -> Data {
        var data = Data(count: count)
        var total = 0
        while total < count {
            let got = data.withUnsafeMutableBytes { buffer in
                pread(descriptor, buffer.baseAddress?.advanced(by: total), count - total, off_t(offset + total))
            }
            if got < 0, errno == EINTR {
                continue
            }
            guard got >= 0 else {
                throw .unreadable(path: url.path(percentEncoded: false))
            }
            if got == 0 {
                break
            }
            total += got
        }
        data.count = total
        return data
    }

    /// The identity of the file now at `url` (it may have been replaced), or the reason it cannot be read.
    static func identity(of url: URL) throws(ChatTranscriptError) -> (inode: UInt64, size: Int) {
        var info = stat()
        guard stat(url.path(percentEncoded: false), &info) == 0 else {
            throw error(errno, url)
        }
        return (UInt64(info.st_ino), Int(info.st_size))
    }

    static func error(_ code: Int32, _ url: URL) -> ChatTranscriptError {
        let path = url.path(percentEncoded: false)
        return switch code {
        case ENOENT, ENOTDIR: .notFound(path: path)
        case EACCES, EPERM: .permissionDenied(path: path)
        default: .unreadable(path: path)
        }
    }
}
