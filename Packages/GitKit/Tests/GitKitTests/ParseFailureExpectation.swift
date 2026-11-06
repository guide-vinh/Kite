import CoreKit
import Testing

/// Expects `body` to throw `GitError.parseFailed` with any detail.
func expectParseFailed(
    _ label: String = "",
    sourceLocation: SourceLocation = #_sourceLocation,
    _ body: () throws -> Void
) {
    do {
        try body()
        Issue.record("\(label): expected parseFailed, nothing was thrown", sourceLocation: sourceLocation)
    } catch let error as GitError {
        if case .parseFailed = error {
            return
        }
        Issue.record("\(label): expected parseFailed, got \(error)", sourceLocation: sourceLocation)
    } catch {
        Issue.record("\(label): expected GitError, got \(error)", sourceLocation: sourceLocation)
    }
}
