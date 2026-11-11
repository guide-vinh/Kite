import CoreKit
import Foundation

/// The image preview (FR-EDIT-38): a file with a previewable image extension (`ImagePreviewFormat`) is decoded off
/// the main actor by the injected `ImageFileLoading`, within `Limits.previewImages`. Only a decoded image replaces the
/// text service's result; an image over the limits or one that does not decode is loaded as before (Get Info with the
/// binary or too-large notice).
extension EditorViewModel {
    /// The image preview for `url`, or `nil` when `url` is no previewable image or it did not decode.
    func loadImage(_ url: URL) async -> ImagePreviewViewModel? {
        guard ImagePreviewFormat(url: url) != nil else {
            return nil
        }
        switch await images.load(url, limits: Limits.previewImages) {
        case let .image(decoded):
            return ImagePreviewViewModel(url: url, image: decoded)
        case .tooLarge:
            logger.info("An image is over the preview limits; showing Get Info instead")
            return nil
        case .undecodable, .unreadable:
            logger.debug("An image did not decode; loading it as a file")
            return nil
        }
    }

    /// Shows `preview` instead of a document or a notice.
    func show(_ preview: ImagePreviewViewModel) {
        show(nil, notice: nil)
        image = preview
    }
}
