import Foundation

/// Asks the user to choose files (File > Open File…, FR-PRJ-11).
@MainActor
protocol FilePicking {
    /// The chosen files in panel order; empty when the user cancelled.
    func pickFiles() async -> [URL]
}
