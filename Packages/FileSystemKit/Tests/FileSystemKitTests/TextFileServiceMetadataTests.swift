import CoreKit
import Darwin
import FileSystemKit
import Foundation
import Testing

/// A save keeps the file's extended attributes and access control list (the atomic rename replaces the inode).
struct TextFileServiceMetadataTests {
    private static let attributeName = "com.kite.test"
    private static let attributeValue: [UInt8] = [0x6B, 0x69, 0x74, 0x65, 0x00, 0xFF]
    private static let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
    private let service = FileManagerTextFileService(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"))

    @Test func keepsExtendedAttributes() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("tagged file.txt", contents: "old\n")
        let path = url.path(percentEncoded: false)
        let set = Self.attributeValue.withUnsafeBytes { bytes in
            setxattr(path, Self.attributeName, bytes.baseAddress, bytes.count, 0, 0)
        }
        try #require(set == 0, "setxattr failed: errno \(errno)")

        _ = try await service.saveOverCurrentCopy("new\n", to: url, format: Self.format)

        #expect(try String(contentsOf: url, encoding: .utf8) == "new\n")
        #expect(Self.attribute(Self.attributeName, atPath: path) == Self.attributeValue)
    }

    @Test func keepsAccessControlList() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("shared file.txt", contents: "old\n")
        let path = url.path(percentEncoded: false)
        try Self.addReadEntryForCurrentUser(atPath: path)
        let before = try #require(Self.aclText(atPath: path))

        _ = try await service.saveOverCurrentCopy("new\n", to: url, format: Self.format)

        #expect(try String(contentsOf: url, encoding: .utf8) == "new\n")
        #expect(Self.aclText(atPath: path) == before)
    }

    private static func attribute(_ name: String, atPath path: String) -> [UInt8]? {
        let size = getxattr(path, name, nil, 0, 0, 0)
        guard size >= 0 else {
            return nil
        }
        var buffer = [UInt8](repeating: 0, count: size)
        let read = buffer.withUnsafeMutableBytes { bytes in
            getxattr(path, name, bytes.baseAddress, bytes.count, 0, 0)
        }
        return read == size ? buffer : nil
    }

    /// Adds `user:<current user> allow read` (an extended ACL entry; no root needed for a file the user owns).
    /// The text form leaves the UUID empty: `acl_from_text` resolves it from the user name.
    private static func addReadEntryForCurrentUser(atPath path: String) throws {
        let account = try #require(getpwuid(getuid()))
        let name = String(cString: account.pointee.pw_name)
        let acl = try #require(acl_from_text("!#acl 1\nuser::\(name):\(getuid()):allow:read\n"))
        defer { acl_free(UnsafeMutableRawPointer(acl)) }
        try #require(acl_set_file(path, ACL_TYPE_EXTENDED, acl) == 0, "acl_set_file failed: errno \(errno)")
    }

    private static func aclText(atPath path: String) -> String? {
        guard let acl = acl_get_file(path, ACL_TYPE_EXTENDED) else {
            return nil
        }
        defer { acl_free(UnsafeMutableRawPointer(acl)) }
        guard let text = acl_to_text(acl, nil) else {
            return nil
        }
        defer { acl_free(UnsafeMutableRawPointer(text)) }
        return String(cString: text)
    }
}
