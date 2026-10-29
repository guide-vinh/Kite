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
