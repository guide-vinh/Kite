import Foundation

/// Resolves the main checkout's root: `--root` if given, else the parent of
/// `git rev-parse --path-format=absolute --git-common-dir` run in the current directory.
enum MainCheckout {
    static func resolve(override: String?, tools: ToolBox) async throws -> URL {
        if let override {
            let url = URL(fileURLWithPath: override, isDirectory: true).standardizedFileURL
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw HarnessError.mainCheckoutUnknown("\(url.path) does not exist")
            }
            return url
        }
        let git = try tools.tool("git")
        let result = try await tools.shell.run(
            git, ["rev-parse", "--path-format=absolute", "--git-common-dir"],
            extraEnvironment: ["GIT_OPTIONAL_LOCKS": "0", "LC_ALL": "C"]
        )
        let path = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard result.succeeded, !path.isEmpty else {
            throw HarnessError
                .mainCheckoutUnknown(result.combined.isEmpty ? "not inside a git checkout" : result.combined)
        }
        return URL(fileURLWithPath: path, isDirectory: true).deletingLastPathComponent().standardizedFileURL
    }
}
