import CoreKit
import Foundation

/// Looks an executable name up on the environment's `PATH`, like a shell would.
public struct PathExecutableLocator: ExecutableLocating {
    private static let pathVariable = "PATH"
    private static let pathListSeparator: Character = ":"
    private static let pathComponentSeparator: Character = "/"

    public init() {}

    public func locate(_ name: String, in environment: ShellEnvironment) -> URL? {
        guard !name.isEmpty, !name.contains(Self.pathComponentSeparator),
              let searchPath = environment.variables[Self.pathVariable]
        else { return nil }
        for directory in searchPath.split(separator: Self.pathListSeparator) where !directory.isEmpty {
            let candidate = URL(fileURLWithPath: String(directory), isDirectory: true).appendingPathComponent(name)
            if ExecutableFileCheck.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }
        return nil
    }
}
