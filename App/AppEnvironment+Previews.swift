import FileSystemKit
import Foundation

/// The composition root's image and Markdown preview wiring.
extension AppEnvironment {
    /// The image decoder, the external link opener and Quick Look (G11); under test the opener and Quick Look do
    /// nothing (no hosted test opens a URL in another app or the system panel).
    /// `clipboardName`: the editor's Copy and Paste pasteboard (`clipboardName(bundle:)`).
    static func previewServices(isUnderTest: Bool, clipboardName: String? = nil) -> EditorPreviewServices {
        EditorPreviewServices(
            images: ImageIOImageFileLoader(),
            externalURLs: isUnderTest ? InertExternalURLOpener() : WorkspaceExternalURLOpener(),
            quickLook: isUnderTest ? InertQuickLookPresenter() : QuickLookPanelPresenter(),
            clipboardName: clipboardName
        )
    }
}
