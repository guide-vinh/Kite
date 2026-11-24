import Foundation
import TerminalCore

/// Turns a ⌘-clicked link into a `TerminalLinkAction` (brief T12 B2, TE-SEC-03, DECISIONS 2026-11-04 Q5).
///
/// 1. `HyperlinkOpenPolicy.decide(uri:isCommandClick: true, projectRoot:localHostNames:)` (pure, lexical).
/// 2. For a local file: the path and the project root are resolved with `URL.resolvingSymlinksInPath()` and the
///    policy decides again on the resolved file URI and root, by whole path components. So a link inside the project
///    that points outside it is **revealed**, not opened, and a project reached through a symlinked folder still
///    counts as inside [design choice: the resolved decision is the one used]. The resolved URL is what is acted on.
/// 3. A file opened in the editor keeps the line target of the URI fragment (`TerminalFileLine`, brief T12w B2), or,
///    without one, of a `:line[:col]` path suffix (step 50 X4b).
///    Plain `path:12:3` text is found by `TerminalPathLocationDetector` and resolved by
///    `TerminalPathLocationResolver`, which ends in the same `fileAction` (brief 49 P3).
enum TerminalLinkRouting {
    static func action(for uri: String, projectRoot: String?, localHostNames: [String]) -> TerminalLinkAction {
        let decision = HyperlinkOpenPolicy.decide(
            uri: uri, isCommandClick: true, projectRoot: projectRoot, localHostNames: localHostNames
        )
        switch decision {
        case let .openWeb(url):
            return .openWeb(url)
        case let .ignore(reason):
            return .ignore(reason)
        case let .openInEditor(path), let .revealInFinder(path):
            if let line = TerminalFileLine.fileLine(fromFragment: URLComponents(string: uri)?.fragment) {
                return fileAction(path: path, line: line, projectRoot: projectRoot)
            }
            let target = lineSuffixTarget(of: path)
            return fileAction(path: target.path, line: target.line, projectRoot: projectRoot)
        }
    }

    /// The path and line of a `file://` link without a line fragment: a `:line[:col]` suffix names the line (step 50
    /// X4b, FR-TERM-55), unless a file whose name really ends that way exists.
    private static func lineSuffixTarget(of path: String) -> (path: String, line: TerminalFileLine?) {
        guard let split = TerminalFileLine.splitLineSuffix(of: path), !FileManager.default.fileExists(atPath: path)
        else {
            return (path, nil)
        }
        return (split.path, split.line)
    }

    /// The decision for a standardized local `path`, made again after resolving symlinks of it and of the root.
    static func fileAction(path: String, line: TerminalFileLine?, projectRoot: String?) -> TerminalLinkAction {
        let resolved = URL(filePath: path).resolvingSymlinksInPath()
        guard let projectRoot, !projectRoot.isEmpty else {
            return .revealInFinder(resolved)
        }
        let resolvedRoot = URL(filePath: projectRoot, directoryHint: .isDirectory)
            .resolvingSymlinksInPath()
            .path(percentEncoded: false)
        let again = HyperlinkOpenPolicy.decide(
            uri: resolved.absoluteString, isCommandClick: true, projectRoot: resolvedRoot, localHostNames: []
        )
        if case .openInEditor = again {
            return .openInEditor(resolved, line)
        }
        return .revealInFinder(resolved)
    }
}
