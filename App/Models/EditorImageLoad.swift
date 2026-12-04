/// How the editor shows a file as an image (`EditorViewModel.loadImage(_:)`).
enum EditorImageLoad {
    /// The decoded image's preview.
    case preview(ImagePreviewViewModel)
    /// An image extension, but the data does not decode (damaged or unsupported): the undecodable-image notice.
    case undecodable
    /// Not shown as an image: the file is loaded as any other file.
    case notAnImage
}
