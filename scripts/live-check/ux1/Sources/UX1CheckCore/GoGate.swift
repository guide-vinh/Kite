import Foundation

/// The Supervisor's go file gate: the live run starts only when `build/live-check/UX1.go` exists. The tool never
/// creates it (it has no code that writes it); this type only decides.
public enum GoGate {
    public static let fileName = "UX1.go"
    public static let folder = "build/live-check"

    public enum Decision: Sendable, Equatable {
        case go
        case refuse(String)
    }

    /// `path` must be `<repo>/build/live-check/UX1.go`; `exists` is what the file system says.
    public static func decide(path: String, exists: Bool) -> Decision {
        let url = URL(fileURLWithPath: path).standardizedFileURL
        guard url.lastPathComponent == fileName,
              url.deletingLastPathComponent().path.hasSuffix("/" + folder)
        else {
            return .refuse("the go file must be \(folder)/\(fileName), got \(path)")
        }
        guard exists else {
            return .refuse("no go file at \(url.path): the Supervisor creates it; this tool never does")
        }
        return .go
    }
}
