import Foundation

/// Why `DemoTestWindow` could not write a PNG.
enum DemoTestError: Error, LocalizedError {
    case nothingToRender

    var errorDescription: String? {
        switch self {
        case .nothingToRender: "The demo window has no content to render."
        }
    }
}
