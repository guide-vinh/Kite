import Darwin
import Foundation

/// The descriptors this process holds open on folders and files at or below a path.
enum OpenDescriptors {
    static func paths(under folder: URL) -> Set<String> {
        guard let resolved = realpath(folder.path(percentEncoded: false), nil) else { return [] }
        defer { free(resolved) }
        let root = String(cString: resolved)
        var found: Set<String> = []
        for descriptor in 0 ..< getdtablesize() {
            var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
            guard fcntl(descriptor, F_GETPATH, &buffer) == 0 else { continue }
            let path = buffer.withUnsafeBufferPointer { $0.baseAddress.map { String(cString: $0) } ?? "" }
            if path == root || path.hasPrefix(root + "/") {
                found.insert(String(path.dropFirst(root.count)))
            }
        }
        return found
    }
}
