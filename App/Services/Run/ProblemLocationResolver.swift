import CoreKit
import Foundation

/// Resolves the paths a compiler printed against the disk (step 47, FR-RUN-08), off the caller's actor: an absolute
/// path as printed; a relative path against the run's folder, then the project root. Only an existing regular file
/// inside the project opens; anything else is unresolved with its reason. Symbolic links are followed before the
/// inside-the-project check, so a link cannot lead out of it; the URL opened is the project root's URL plus the path
/// inside it (as the tree names the file). Reads file attributes only, never contents.
struct ProblemLocationResolver: Sendable {
    /// One location per problem, in order; each distinct path is checked once.
    @concurrent
    func locations(for problems: [BuildProblem], runFolder: URL, projectRoot: URL) async -> [ProblemLocation] {
        var cache: [String: ProblemLocation] = [:]
        return problems.map { problem in
            if let known = cache[problem.path] {
                return known
            }
            let location = location(of: problem.path, runFolder: runFolder, projectRoot: projectRoot)
            cache[problem.path] = location
            return location
        }
    }

    /// The location of one printed path.
    func location(of path: String, runFolder: URL, projectRoot: URL) -> ProblemLocation {
        let root = projectRoot.standardizedFileURL.resolvingSymlinksInPath()
        let candidates = (path as NSString).isAbsolutePath
            ? [URL(filePath: path, directoryHint: .notDirectory)]
            : [runFolder, root].map { $0.appending(path: path, directoryHint: .notDirectory) }
        var reason = ProblemUnresolvedReason.missing
        for candidate in candidates {
            let resolved = candidate.standardizedFileURL.resolvingSymlinksInPath()
            var isDirectory: ObjCBool = false
            let path = resolved.path(percentEncoded: false)
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
                continue
            }
            guard let relative = Self.relativePath(of: resolved, inside: root) else {
                reason = .outsideProject
                continue
            }
            guard !isDirectory.boolValue, Self.isRegularFile(resolved) else {
                reason = .notARegularFile
                continue
            }
            return .file(projectRoot.appending(path: relative, directoryHint: .notDirectory), relativePath: relative)
        }
        return .unresolved(reason)
    }

    /// `url`'s path below `root`, or `nil` when it is not inside it (the root itself is not a file inside it).
    static func relativePath(of url: URL, inside root: URL) -> String? {
        let rootComponents = root.pathComponents
        let components = url.pathComponents
        guard components.count > rootComponents.count, components.starts(with: rootComponents) else {
            return nil
        }
        return components.dropFirst(rootComponents.count).joined(separator: "/")
    }

    private static func isRegularFile(_ url: URL) -> Bool {
        // Unreadable attributes: not known to be a regular file, so the row does not open (it says why instead).
        let type = try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.type]
        return (type as? FileAttributeType) == .typeRegular
    }
}
