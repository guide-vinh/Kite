import CoreKit
import Foundation

/// Builds the patch `git apply` needs to apply ONE hunk of a parsed diff on its own. Pure: no I/O, no logging.
///
/// - Header: `diff --git`, then `new file mode` / `deleted file mode` for an added / deleted file, then `---` / `+++`.
///   A rename or copy is written as a change of the NEW path only (both sides name it), so unstaging a hunk keeps the
///   staged rename. Mode changes are left out: a hunk action moves content, never the file's mode.
/// - The anchored side keeps its start line (the side `git apply` matches: old when applied forward, new when applied
///   in reverse); the other side's start is recomputed as if this were the only hunk, as `git add -p` does.
/// - Lines are the parsed text's UTF-8 bytes plus `\r` when the line had one, then `\n`; a line followed by
///   `\ No newline at end of file` gets that marker back.
/// - Refused (`.hunkUnsupported`): binary, type change, and any line whose text holds U+FFFD (the parser's lossy
///   decode cannot be turned back into the file's bytes).
enum HunkPatchBuilder {
    enum Direction: Sendable, Equatable {
        /// `git apply` (stage): the patch's old side must match.
        case forward
        /// `git apply -R` (unstage, discard): the patch's new side must match.
        case reverse
    }

    static let noFile = Array("/dev/null".utf8)
    static let oldPrefix = "a/"
    static let newPrefix = "b/"
    static let defaultFileMode = "100644"
    static let noNewlineMarker = Array("\\ No newline at end of file\n".utf8)
    static let lineFeed = UInt8(ascii: "\n")
    static let carriageReturn = UInt8(ascii: "\r")
    static let replacementCharacter: Character = "\u{FFFD}"

    static func patch(_ selection: GitHunkSelection, direction: Direction) throws(GitError) -> Data {
        try checkSupported(selection)
        var bytes = header(selection.file.change, path: selection.request.path, file: selection.file)
        bytes += hunkHeader(selection.hunk, direction: direction)
        for line in selection.hunk.lines {
            bytes += body(line)
        }
        return Data(bytes)
    }

    private static func checkSupported(_ selection: GitHunkSelection) throws(GitError) {
        if selection.file.isBinary {
            throw .hunkUnsupported(.binary)
        }
        if selection.file.change == .typeChanged {
            throw .hunkUnsupported(.typeChange)
        }
        if selection.hunk.lines.contains(where: { $0.text.contains(replacementCharacter) }) {
            throw .hunkUnsupported(.undecodableText)
        }
    }

    private static func header(_ change: GitDiffChange, path: GitRepositoryPath, file: GitFileDiff) -> [UInt8] {
        let old = PatchPathQuoting.name(oldPrefix, path)
        let new = PatchPathQuoting.name(newPrefix, path)
        var lines = [Array("diff --git ".utf8) + old + [UInt8(ascii: " ")] + new]
        switch change {
        case .added:
            lines.append(Array("new file mode \(file.newMode ?? defaultFileMode)".utf8))
            lines += [Array("--- ".utf8) + noFile, Array("+++ ".utf8) + new]
        case .deleted:
            lines.append(Array("deleted file mode \(file.oldMode ?? defaultFileMode)".utf8))
            lines += [Array("--- ".utf8) + old, Array("+++ ".utf8) + noFile]
        case .modified, .renamed, .copied, .typeChanged:
            lines += [Array("--- ".utf8) + old, Array("+++ ".utf8) + new]
        }
        return lines.flatMap { $0 + [lineFeed] }
    }

    /// `@@ -a,b +c,d @@` with the side `direction` does not match recomputed from the anchored one.
    static func hunkHeader(_ hunk: GitDiffHunk, direction: Direction) -> [UInt8] {
        var oldStart = hunk.oldStart
        var newStart = hunk.newStart
        switch direction {
        case .forward:
            newStart = start(count: hunk.newCount, linesBefore: linesBefore(start: oldStart, count: hunk.oldCount))
        case .reverse:
            oldStart = start(count: hunk.oldCount, linesBefore: linesBefore(start: newStart, count: hunk.newCount))
        }
        return Array("@@ -\(oldStart),\(hunk.oldCount) +\(newStart),\(hunk.newCount) @@\n".utf8)
    }

    /// The lines of the file above the hunk: git writes an empty side's start as the line BEFORE it.
    private static func linesBefore(start: Int, count: Int) -> Int {
        count == 0 ? start : start - 1
    }

    private static func start(count: Int, linesBefore: Int) -> Int {
        count == 0 ? linesBefore : linesBefore + 1
    }

    private static func body(_ line: GitDiffLine) -> [UInt8] {
        var bytes = [prefix(line.kind)] + Array(line.text.utf8)
        if line.hasCarriageReturn {
            bytes.append(carriageReturn)
        }
        bytes.append(lineFeed)
        if line.isMissingFinalNewline {
            bytes += noNewlineMarker
        }
        return bytes
    }

    private static func prefix(_ kind: GitDiffLineKind) -> UInt8 {
        switch kind {
        case .context: DiffHunkBody.contextPrefix
        case .addition: DiffHunkBody.additionPrefix
        case .deletion: DiffHunkBody.deletionPrefix
        }
    }
}
