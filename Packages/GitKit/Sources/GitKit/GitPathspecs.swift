import CoreKit
import Foundation

/// Turns `GitRepositoryPath`s into what git reads: NUL-terminated stdin for `--pathspec-from-file=-
/// --pathspec-file-nul` (exact bytes, any encoding), or command-line arguments (valid UTF-8 only). Commands using
/// either also pass `--literal-pathspecs`, so the bytes are matched literally.
enum GitPathspecs {
    static let fromStandardInputArguments = ["--pathspec-from-file=-", "--pathspec-file-nul"]
    static let terminator: UInt8 = 0

    /// Each path's exact bytes followed by NUL.
    static func standardInput(_ paths: [GitRepositoryPath]) -> Data {
        var data = Data()
        for path in paths {
            data.append(contentsOf: path.bytes)
            data.append(terminator)
        }
        return data
    }

    /// The path as one argv string. An empty path, one with a NUL byte (impossible in argv) or one that is not valid
    /// UTF-8 (a `String` argument cannot carry its bytes exactly) → `.unsupportedPath`.
    static func commandLineArgument(_ path: GitRepositoryPath) throws(GitError) -> String {
        guard !path.bytes.isEmpty, !path.bytes.contains(terminator), let text = path.utf8String else {
            throw .unsupportedPath
        }
        return text
    }
}
