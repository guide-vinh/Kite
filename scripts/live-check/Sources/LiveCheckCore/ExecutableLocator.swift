import Foundation

/// Finds a tool by name on a `PATH` value at run time (no hardcoded tool paths). `isExecutable` is injected so the
/// search is testable.
public struct ExecutableLocator: Sendable {
    public let searchPath: String
    public let isExecutable: @Sendable (String) -> Bool

    public init(searchPath: String, isExecutable: @escaping @Sendable (String) -> Bool) {
        self.searchPath = searchPath
        self.isExecutable = isExecutable
    }

    public func locate(_ name: String) -> URL? {
        for folder in searchPath.split(separator: ":") where !folder.isEmpty {
            let candidate = URL(fileURLWithPath: String(folder), isDirectory: true)
                .appendingPathComponent(name, isDirectory: false)
            if isExecutable(candidate.path) {
                return candidate
            }
        }
        return nil
    }
}
