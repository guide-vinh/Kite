import FileSystemKit
import Foundation

/// The composition root's image and Markdown preview wiring.
extension AppEnvironment {
    /// The image decoder and the external link opener; under test the opener does nothing (no hosted test opens a
    /// URL in another app).
    static func previewServices(isUnderTest: Bool) -> EditorPreviewServices {
        EditorPreviewServices(
            images: ImageIOImageFileLoader(),
            externalURLs: isUnderTest ? InertExternalURLOpener() : WorkspaceExternalURLOpener()
        )
    }
}
