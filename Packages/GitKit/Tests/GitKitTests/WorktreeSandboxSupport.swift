import CoreKit
import Foundation
import Testing

/// Helpers for the worktree service tests against real git.
extension GitTestSandbox {
    /// `branch.<branch>.kiteBase`, or `nil` when git has no such key.
    func recordedBase(of branch: String, in repository: URL) async throws -> String? {
        let result = try await gitResult(["config", "--get", "branch.\(branch).kiteBase"], in: repository)
        guard result.status == .exited(0) else { return nil }
        return String(decoding: result.standardOutput, as: UTF8.self).trimmingCharacters(in: .newlines)
    }

    func localBranches(in repository: URL) async throws -> [String] {
        try await gitOutput(["for-each-ref", "--format=%(refname:short)", "refs/heads/"], in: repository)
            .split(separator: "\n").map(String.init)
    }

    func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }
}

/// The same folder once symbolic links (`/var` → `/private/var`) are resolved.
func sameFolder(_ lhs: URL, _ rhs: URL) -> Bool {
    lhs.resolvingSymlinksInPath().standardizedFileURL.path == rhs.resolvingSymlinksInPath().standardizedFileURL.path
}
