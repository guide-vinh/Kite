/// Where a detected project task comes from.
public enum ProjectTaskKind: Sendable, Equatable, Hashable, Codable {
    /// A target of the root Makefile.
    case make
    /// A `scripts` entry of the root `package.json`, run by `PackageManager`.
    case packageScript(PackageManager)
    /// `swift build` or `swift test` of a `Package.swift`.
    case swiftPackage

    /// The part of `ProjectTask.id` that names the kind.
    public var idComponent: String {
        switch self {
        case .make: "make"
        case let .packageScript(manager): "script." + manager.rawValue
        case .swiftPackage: "swift"
        }
    }
}
