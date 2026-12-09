import Foundation

/// What the terminal's image viewer says instead of an image (G11, FR-TERM-100): never a blank pane.
enum TerminalImageViewerMessage: Sendable, Equatable {
    /// Nothing is at the printed path (yet): the viewer keeps checking, so an image written later appears.
    case missing(name: String)
    /// The file is there but does not decode as an image.
    case notAnImage(name: String)
    /// Over `Limits.previewImages`: not decoded (Quick Look can still show it).
    case tooLarge(name: String)
    /// The file is there but could not be read.
    case unreadable(name: String)
    /// Open Last Image in Terminal Output found no image path in the tab's output.
    case noImages

    /// The text, from the `Terminal` table.
    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case let .missing(name):
            String(
                localized: "terminal.imageViewer.missing",
                defaultValue: "“\(name)” isn’t there. It may have moved, or it isn’t written yet.",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let .notAnImage(name):
            String(
                localized: "terminal.imageViewer.notAnImage",
                defaultValue: "“\(name)” isn’t an image Kite can show.",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let .tooLarge(name):
            String(
                localized: "terminal.imageViewer.tooLarge",
                defaultValue: "“\(name)” is too large to show here. Quick Look can still show it.",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case let .unreadable(name):
            String(
                localized: "terminal.imageViewer.unreadable",
                defaultValue: "Kite can’t read “\(name)”.",
                table: "Terminal", bundle: bundle, locale: locale
            )
        case .noImages:
            String(
                localized: "terminal.imageViewer.noImages",
                defaultValue: "No image path in this tab’s output yet.",
                table: "Terminal", bundle: bundle, locale: locale
            )
        }
    }
}
