import FileSystemKit
import Foundation

/// The composition root's image and Markdown preview wiring.
extension AppEnvironment {
    /// The image decoder, the external link opener and Quick Look (G11); under test the opener and Quick Look do
    /// nothing (no hosted test opens a URL in another app or the system panel).
    static func previewServices(isUnderTest: Bool) -> EditorPreviewServices {
        EditorPreviewServices(
            images: ImageIOImageFileLoader(),
            externalURLs: isUnderTest ? InertExternalURLOpener() : WorkspaceExternalURLOpener(),
            quickLook: isUnderTest ? InertQuickLookPresenter() : QuickLookPanelPresenter()
        )
    }
}
