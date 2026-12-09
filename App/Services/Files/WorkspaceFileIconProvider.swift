import AppKit
import UniformTypeIdentifiers

/// `FileIconProviding` backed by `NSWorkspace` (the icons Finder shows). Lookups run off the main actor
/// (`@concurrent`); `NSWorkspace`'s icon methods are safe to call from any thread. Type and folder keys never
/// touch the disk.
struct WorkspaceFileIconProvider: FileIconProviding {
    @concurrent
    func icon(for key: FileIconKey) async -> NSImage {
        switch key {
        case let .type(fileExtension):
            let type = fileExtension.isEmpty ? nil : UTType(filenameExtension: fileExtension)
            return NSWorkspace.shared.icon(for: type ?? .data)
        case .folder:
            return NSWorkspace.shared.icon(for: .folder)
        case let .path(path):
            return NSWorkspace.shared.icon(forFile: path)
        }
    }
}
