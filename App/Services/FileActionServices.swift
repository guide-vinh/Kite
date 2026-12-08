import CoreKit

/// What the file tree's context menu actions use: the file operation service (CoreKit protocol, FileSystemKit
/// implementation) and the small system adapters (Finder, default app, clipboard). Built by `AppEnvironment`.
struct FileActionServices: Sendable {
    let fileOperations: any FileOperating
    /// Copies files dropped on the tree into the project.
    let importer: any FileImporting
    let revealer: any FileRevealing
    let opener: any DefaultAppOpening
    let pasteboard: any PasteboardWriting
}
