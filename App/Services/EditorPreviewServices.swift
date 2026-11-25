import CoreKit

/// What the image preview and the Markdown preview use from the outside: the image decoder (CoreKit protocol,
/// FileSystemKit implementation) and the opener of confirmed external links. Built by `AppEnvironment`. The terminal's
/// image viewer (G11) decodes with the same `images` and hands files to `quickLook`.
struct EditorPreviewServices: Sendable {
    let images: any ImageFileLoading
    let externalURLs: any ExternalURLOpening
    /// The system Quick Look panel; inert unless the composition root gives the real one.
    let quickLook: any QuickLookPresenting

    init(
        images: any ImageFileLoading,
        externalURLs: any ExternalURLOpening,
        quickLook: any QuickLookPresenting = InertQuickLookPresenter()
    ) {
        self.images = images
        self.externalURLs = externalURLs
        self.quickLook = quickLook
    }
}
