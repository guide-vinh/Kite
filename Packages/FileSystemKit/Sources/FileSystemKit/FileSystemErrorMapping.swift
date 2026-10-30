import CoreKit
import Foundation

/// Maps Cocoa/POSIX errors from `FileManager`/`URL` APIs to `FileSystemError`.
enum FileSystemErrorMapping {
    static func map(_ error: any Error, url: URL) -> FileSystemError {
        let nsError = error as NSError
        if let mapped = map(domain: nsError.domain, code: nsError.code, url: url) {
            return mapped
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError,
           let mapped = map(domain: underlying.domain, code: underlying.code, url: url)
        {
            return mapped
        }
        return .readFailed(url, code: nsError.code)
    }

    /// Maps an error of a create, rename or move-to-Trash call. An existing destination → `.nameTaken`, no
    /// permission → `.permissionDenied`, a missing item → `.notFound`; anything else → `fallback` (`.writeFailed`
    /// or `.trashFailed`) with the error's code.
    static func mapOperation(
        _ error: any Error,
        url: URL,
        fallback: (URL, Int) -> FileSystemError
    ) -> FileSystemError {
        let nsError = error as NSError
        if let mapped = mapOperation(domain: nsError.domain, code: nsError.code, url: url) {
            return mapped
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError,
           let mapped = mapOperation(domain: underlying.domain, code: underlying.code, url: url)
        {
            return mapped
        }
        return fallback(url, nsError.code)
    }

    /// Maps a POSIX `errno` from a create or rename system call (`EEXIST` → `.nameTaken`, …).
    static func mapOperation(errno code: Int32, url: URL) -> FileSystemError {
        mapOperation(domain: NSPOSIXErrorDomain, code: Int(code), url: url) ?? .writeFailed(url, code: Int(code))
    }

    private static func mapOperation(domain: String, code: Int, url: URL) -> FileSystemError? {
        switch (domain, code) {
        case (NSCocoaErrorDomain, NSFileWriteFileExistsError), (NSPOSIXErrorDomain, Int(EEXIST)),
             (NSPOSIXErrorDomain, Int(ENOTEMPTY)):
            .nameTaken(url)
        case (NSCocoaErrorDomain, NSFileWriteNoPermissionError):
            .permissionDenied(url)
        default:
            map(domain: domain, code: code, url: url)
        }
    }

    private static func map(domain: String, code: Int, url: URL) -> FileSystemError? {
        switch domain {
        case NSCocoaErrorDomain:
            switch code {
            case NSFileNoSuchFileError, NSFileReadNoSuchFileError: .notFound(url)
            case NSFileReadNoPermissionError: .permissionDenied(url)
            default: nil
            }
        case NSPOSIXErrorDomain:
            switch code {
            case Int(ENOENT): .notFound(url)
            case Int(EACCES), Int(EPERM): .permissionDenied(url)
            case Int(ENOTDIR): .notADirectory(url)
            default: nil
            }
        default:
            nil
        }
    }
}
