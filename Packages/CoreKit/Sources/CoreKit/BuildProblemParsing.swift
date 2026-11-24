/// Turns compiler and linter output text into problems. Pure and synchronous; callers run it off the main actor.
public protocol BuildProblemParsing: Sendable {
    func report(for output: String) -> BuildProblemReport
}
