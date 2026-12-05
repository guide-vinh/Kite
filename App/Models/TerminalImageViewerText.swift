import Foundation

/// The image viewer's texts (G11), from the `Terminal` table.
enum TerminalImageViewerText {
    /// The header's buttons.
    enum Button: CaseIterable {
        case previous
        case next
        case quickLook
        case close

        func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
            switch self {
            case .previous:
                String(
                    localized: "terminal.imageViewer.previous", defaultValue: "Previous Image",
                    table: "Terminal", bundle: bundle, locale: locale
                )
            case .next:
                String(
                    localized: "terminal.imageViewer.next", defaultValue: "Next Image",
                    table: "Terminal", bundle: bundle, locale: locale
                )
            case .quickLook:
                String(
                    localized: "terminal.imageViewer.quickLook", defaultValue: "Quick Look",
                    table: "Terminal", bundle: bundle, locale: locale
                )
            case .close:
                String(
                    localized: "terminal.imageViewer.close", defaultValue: "Close Image Viewer",
                    table: "Terminal", bundle: bundle, locale: locale
                )
            }
        }
    }

    /// The viewer's name ("Image Viewer"): an image viewer tab's title while it shows no image (IMGLINK).
    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "terminal.imageViewer.label", defaultValue: "Image Viewer",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    /// "2 of 5": the shown image's place among the images the tab printed.
    static func position(_ number: Int, of count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let shown = number.formatted(.number.locale(locale))
        let total = count.formatted(.number.locale(locale))
        return String(
            localized: "terminal.imageViewer.position", defaultValue: "\(shown) of \(total)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }
}
