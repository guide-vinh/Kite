import CoreKit
import Foundation

/// The image preview (FR-EDIT-38): a file with a previewable image extension (`ImagePreviewFormat`) is decoded off
/// the main actor by the injected `ImageFileLoading`, within `Limits.previewImages`. Only a decoded image replaces the
/// text service's result; one that does not decode shows Get Info with the undecodable-image notice, and one over the
/// limits is loaded as before (Get Info with the binary or too-large notice).
extension EditorViewModel {
    /// What the editor shows for `url` as an image: its preview, the "can't display" notice for a file with an image
    /// extension that does not decode (AUDIT3 IM2: before, it fell through to the text service's plain "Binary file"
    /// notice, which gave no reason), or `.notAnImage` to load it as a file (no image extension, over the preview
    /// limits, or unreadable: the file load shows the too-large notice or the read error).
    func loadImage(_ url: URL) async -> EditorImageLoad {
        guard ImagePreviewFormat(url: url) != nil else {
            return .notAnImage
        }
        switch await images.load(url, limits: Limits.previewImages) {
        case let .image(decoded):
            return .preview(ImagePreviewViewModel(url: url, image: decoded))
        case .tooLarge:
            logger.info("An image is over the preview limits; showing Get Info instead")
            return .notAnImage
        case .undecodable:
            logger.debug("An image did not decode; showing the undecodable notice")
            return .undecodable
        case .unreadable:
            logger.debug("An image could not be read; loading it as a file")
            return .notAnImage
        }
    }

    /// Shows `preview` instead of a document or a notice.
    func show(_ preview: ImagePreviewViewModel) {
        show(nil, notice: nil)
        image = preview
    }
}
