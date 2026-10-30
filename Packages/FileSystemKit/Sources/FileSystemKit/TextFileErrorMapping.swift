import CoreKit
import Foundation

/// Maps POSIX and Cocoa errors to `TextFileError`; anything unrecognized becomes `fallback`.
enum TextFileErrorMapping {
    static func map(
        _ error: POSIXError,
        path: String,
        fallback: (String) -> TextFileError
    ) -> TextFileError {
        map(posixCode: error.code, path: path) ?? fallback(path)
    }

    static func map(_ error: any Error, path: String, fallback: (String) -> TextFileError) -> TextFileError {
        let nsError = error as NSError
        if let mapped = map(domain: nsError.domain, code: nsError.code, path: path) {
            return mapped
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError,
           let mapped = map(domain: underlying.domain, code: underlying.code, path: path)
        {
            return mapped
        }
        return fallback(path)
    }

    private static func map(domain: String, code: Int, path: String) -> TextFileError? {
        switch domain {
        case NSCocoaErrorDomain:
            switch code {
            case NSFileNoSuchFileError, NSFileReadNoSuchFileError: .notFound(path: path)
            case NSFileReadNoPermissionError, NSFileWriteNoPermissionError: .permissionDenied(path: path)
            default: nil
            }
        case NSPOSIXErrorDomain:
            POSIXErrorCode(rawValue: Int32(truncatingIfNeeded: code)).flatMap { map(posixCode: $0, path: path) }
        default:
            nil
        }
    }

    private static func map(posixCode: POSIXErrorCode, path: String) -> TextFileError? {
        switch posixCode {
        case .ENOENT, .ENOTDIR: .notFound(path: path)
        case .EACCES, .EPERM: .permissionDenied(path: path)
        case .EISDIR: .isDirectory(path: path)
        default: nil
        }
    }
}
