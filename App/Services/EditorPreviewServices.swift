import CoreKit

/// What the image preview and the Markdown preview use from the outside: the image decoder (CoreKit protocol,
/// FileSystemKit implementation) and the opener of confirmed external links. Built by `AppEnvironment`.
struct EditorPreviewServices: Sendable {
    let images: any ImageFileLoading
    let externalURLs: any ExternalURLOpening
}
