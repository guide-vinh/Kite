import Foundation

/// One screenshot of the copy's window, and a note when it is unusable (blank without Screen Recording permission).
struct ScreenshotResult: Sendable {
    let url: URL?
    let note: String?

    static let blankNote = "screenshot blank: Screen Recording permission missing for the calling process"
}
