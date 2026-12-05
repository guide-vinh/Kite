/// The JavaScript package manager that runs a project's `package.json` scripts, chosen from the lockfile next to it.
public enum PackageManager: String, Sendable, Equatable, Hashable, CaseIterable, Codable {
    case npm
    case pnpm
    case yarn
    case bun

    /// The executable word typed in front of `run <script>`.
    public var executable: String {
        rawValue
    }
}
