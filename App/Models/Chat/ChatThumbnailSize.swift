import CoreGraphics
import CoreKit

/// The size a chat thumbnail takes before and after it is decoded (CHATVIEW, design §11: no jump when it arrives):
/// the image's pixel size from its header, fitted into `maxSide`, at least `minSide` on each side; a fixed aspect when
/// the header was not read. Pure.
enum ChatThumbnailSize {
    static func size(pixelWidth: Int?, pixelHeight: Int?, maxSide: CGFloat, minSide: CGFloat) -> CGSize {
        guard let width = pixelWidth, let height = pixelHeight, width > 0, height > 0 else {
            return CGSize(width: maxSide, height: (maxSide / Layout.chatThumbnailUnknownAspect).rounded())
        }
        let longest = CGFloat(max(width, height))
        let scale = min(1, maxSide / longest)
        return CGSize(
            width: max(minSide, (CGFloat(width) * scale).rounded()),
            height: max(minSide, (CGFloat(height) * scale).rounded())
        )
    }

    static func size(of image: ChatImageRef, maxSide: CGFloat, minSide: CGFloat) -> CGSize {
        size(pixelWidth: image.pixelWidth, pixelHeight: image.pixelHeight, maxSide: maxSide, minSide: minSide)
    }
}
