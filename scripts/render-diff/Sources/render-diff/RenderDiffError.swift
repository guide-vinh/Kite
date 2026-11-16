import Foundation

/// Why `render-diff` cannot run.
enum RenderDiffError: Error, LocalizedError {
    case usage
    case badTolerance(String)
    case unreadableFolder(String)

    var errorDescription: String? {
        switch self {
        case .usage:
            "usage: render-diff <dirA> <dirB> [--tolerance n]   (n: 0...255 per channel, default 0)"
        case let .badTolerance(value):
            "render-diff: --tolerance wants a number from 0 to 255, not \(value)"
        case let .unreadableFolder(path):
            "render-diff: cannot list the folder \(path)"
        }
    }
}
