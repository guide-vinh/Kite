import Foundation

/// Exit status and output of one external tool run.
struct ShellResult: Sendable {
    let status: Int32
    let output: String
    let errorOutput: String

    var succeeded: Bool {
        status == 0
    }

    /// Output and error output, trimmed, for messages.
    var combined: String {
        [output, errorOutput].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}
