import Darwin
import Foundation

/// Keeps checks that run without a click away from automounted folders (SECFIX 4). Looking up a name under an
/// automount trigger such as `/net/<host>` makes macOS's automounter contact that host, so a path an agent or a
/// program printed must not be looked up merely because the pointer passed over it (⌘-hover), or because the
/// printed images were listed. A click still resolves such a path normally.
///
/// The automount roots are the autofs mount points mounted now (from `getfsstat`, e.g. `/System/Volumes/Data/home`)
/// plus the map points `auto_master` ships with (`/net` for `-hosts`, `/Network` holding `/Network/Servers` for
/// `-fstab`), which exist only once automountd has mounted them. Symlinks are followed by reading them (never by
/// looking up their targets), so a link into an automounted folder is caught too.
public enum TerminalAutomountGuard {
    /// `auto_master`'s standard map points (see `man auto_master`), checked even when nothing is mounted there.
    static let standardRoots = ["/net", "/Network"]
    static let autofsType = "autofs"
    static let separator = "/"
    static let currentComponent = "."
    static let parentComponent = ".."
    /// Symlinks followed while resolving one path, as the kernel's `MAXSYMLINKS`; more is treated as a loop.
    static let maxSymlinkHops = 32

    /// The automount roots now: the standard map points plus every mounted autofs file system.
    public static func roots() -> [String] {
        standardRoots + mountedAutofsRoots()
    }

    /// `path` with every symlink resolved, when neither it nor any link target along the way lies in one of `roots`
    /// (`nil` otherwise, or for a symlink loop). Only `readlink` touches the file system, and only for names outside
    /// `roots`. A missing component simply stays as written.
    public static func localPath(_ path: String, roots: [String]) -> String? {
        guard path.hasPrefix(separator) else { return nil }
        var pending = components(path)
        var resolved: [String] = []
        var hops = 0
        while !pending.isEmpty {
            let component = pending.removeFirst()
            if component == currentComponent {
                continue
            }
            if component == parentComponent {
                _ = resolved.popLast()
                continue
            }
            let candidate = joined(resolved + [component])
            if isInside(candidate, roots: roots) {
                return nil
            }
            // `try?`: an error means "not a symlink" (a file, a folder or nothing); the name stays as written.
            guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: candidate) else {
                resolved.append(component)
                continue
            }
            hops += 1
            guard hops <= maxSymlinkHops else { return nil }
            if target.hasPrefix(separator) {
                resolved = []
            }
            pending = components(target) + pending
        }
        return joined(resolved)
    }

    /// Whether `path` is one of `roots` or below one (whole components; `/network` is not `/net`). Compared as the
    /// file system names them: APFS and HFS+ volumes are case- and normalization-insensitive by default, so `/NET/h`
    /// and a decomposed spelling reach the same automount trigger (`comparable(_:)`).
    static func isInside(_ path: String, roots: [String]) -> Bool {
        let path = comparable(path)
        return roots.contains { root in
            let folded = comparable(root)
            let trimmed = folded.hasSuffix(separator) ? String(folded.dropLast()) : folded
            return path == trimmed || path.hasPrefix(trimmed + separator)
        }
    }

    /// `name` precomposed (NFC) and case-folded, so names the file system treats as one compare equal.
    static func comparable(_ name: String) -> String {
        name.precomposedStringWithCanonicalMapping.folding(options: .caseInsensitive, locale: nil)
    }

    private static func components(_ path: String) -> [String] {
        path.split(separator: separator, omittingEmptySubsequences: true).map(String.init)
    }

    private static func joined(_ components: [String]) -> String {
        separator + components.joined(separator: separator)
    }

    /// Mount points of the mounted autofs file systems (`getfsstat`, no waiting on any file system).
    private static func mountedAutofsRoots() -> [String] {
        let count = getfsstat(nil, 0, MNT_NOWAIT)
        guard count > 0 else { return [] }
        // `statfs` names both a struct and a function in Darwin; a typed buffer avoids the ambiguity. getfsstat fills
        // the entries it reports, and only those are read.
        let capacity = Int(count)
        let buffer = UnsafeMutablePointer<statfs>.allocate(capacity: capacity)
        defer { buffer.deallocate() }
        let size = Int32(MemoryLayout<statfs>.stride * capacity)
        let filled = getfsstat(buffer, size, MNT_NOWAIT)
        guard filled > 0 else { return [] }
        var roots: [String] = []
        for index in 0 ..< min(Int(filled), capacity) {
            var mount = buffer[index]
            if cString(&mount.f_fstypename) == autofsType {
                roots.append(cString(&mount.f_mntonname))
            }
        }
        return roots
    }

    /// The NUL-terminated text in a fixed-size C character array.
    private static func cString(_ field: inout some Any) -> String {
        withUnsafeBytes(of: &field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}
