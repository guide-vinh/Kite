import Foundation
import TerminalCore

/// Turns a ⌘-clicked `path:line[:col]` into a `TerminalLinkAction` (brief 49 P3, FR-TERM-26). Touches the file
/// system, so `action(for:shellFolder:projectRoot:)` runs off the main actor.
///
/// - An absolute path is used as printed. A relative one (`a/b.c`, `./x`, `../x`) is tried against the shell's
///   current folder, then against the project root (either may be missing; the same folder is tried once).
/// - The first candidate that is an existing **regular file** after resolving symlinks wins; directories and missing
///   files are skipped. None → `nil` (the caller does nothing and logs without the path).
/// - The decision is `TerminalLinkRouting.fileAction`, the one `file://` links get: inside the project (symlinks of
///   both resolved) → `.openInEditor(url, TerminalFileLine)`; outside or with no project → `.revealInFinder`.
/// - Step 50 X4b (FR-TERM-55): an agent tool path or a bare path (`TerminalPathLocationForm.requiresProjectFile`)
///   takes the first candidate that opens in the editor; outside the project, or with no project, it gives `nil`
///   (never Finder). It opens at line 1 when no line was printed.
enum TerminalPathLocationResolver {
    private static let pathSeparator = "/"

    /// `resolve(_:shellFolder:projectRoot:)` on the global concurrent executor, never on the caller's actor.
    @concurrent
    static func action(
        for location: TerminalPathLocation,
        shellFolder: URL?,
        projectRoot: String?,
        skipsAutomounts: Bool = false
    ) async -> TerminalLinkAction? {
        resolve(location, shellFolder: shellFolder, projectRoot: projectRoot, skipsAutomounts: skipsAutomounts)
    }

    /// The action for `location`, or `nil` when no candidate is an existing regular file. Blocking file system calls.
    /// `skipsAutomounts` (a hover, not a click): a candidate in or linked into an automounted folder is skipped
    /// without being looked up (`TerminalAutomountGuard`).
    static func resolve(
        _ location: TerminalPathLocation,
        shellFolder: URL?,
        projectRoot: String?,
        skipsAutomounts: Bool = false
    ) -> TerminalLinkAction? {
        let line = TerminalFileLine(line: location.line, column: location.column)
        let automountRoots = skipsAutomounts ? TerminalAutomountGuard.roots() : nil
        for candidate in candidates(for: location.path, shellFolder: shellFolder, projectRoot: projectRoot)
            where isRegularFile(candidate, avoiding: automountRoots)
        {
            let action = TerminalLinkRouting.fileAction(path: candidate, line: line, projectRoot: projectRoot)
            guard location.form.requiresProjectFile else {
                return action
            }
            if case .openInEditor = action {
                return action
            }
        }
        return nil
    }

    /// The absolute, lexically standardized paths to try, in order, without repeats.
    static func candidates(for path: String, shellFolder: URL?, projectRoot: String?) -> [String] {
        if path.hasPrefix(pathSeparator) {
            return [standardized(path)]
        }
        let bases = [shellFolder?.path(percentEncoded: false), projectRoot].compactMap { base -> String? in
            guard let base, base.hasPrefix(pathSeparator) else {
                return nil
            }
            return base
        }
        var seen: Set<String> = []
        return bases.compactMap { base in
            let candidate = URL(filePath: base, directoryHint: .isDirectory).appending(path: path)
                .standardizedFileURL.path(percentEncoded: false)
            return seen.insert(candidate).inserted ? candidate : nil
        }
    }

    private static func standardized(_ path: String) -> String {
        URL(filePath: path).standardizedFileURL.path(percentEncoded: false)
    }

    /// True when `path`, symlinks resolved, is an existing regular file; false without a lookup when it is in or
    /// linked into one of `automountRoots`.
    private static func isRegularFile(_ path: String, avoiding automountRoots: [String]?) -> Bool {
        let resolved: URL
        if let automountRoots {
            guard let local = TerminalAutomountGuard.localPath(path, roots: automountRoots) else { return false }
            resolved = URL(filePath: local)
        } else {
            resolved = URL(filePath: path).resolvingSymlinksInPath()
        }
        // `try?`: an item whose attributes cannot be read is treated as missing (the click then does nothing).
        let values = try? resolved.resourceValues(forKeys: [.isRegularFileKey])
        return values?.isRegularFile == true
    }
}
