import Foundation

/// What the own terminal view does with a ⌘-clicked link once `TerminalLinkRouting` decided (brief T12 B2,
/// TE-SEC-03, DECISIONS 2026-11-04 Q5). Injected through `TerminalGridView`'s initializer; tests pass a spy. No
/// implementation may launch a file: files are opened in Kite's editor or revealed in Finder.
@MainActor
protocol TerminalLinkHandling: AnyObject {
    /// An `http` / `https` URL with a host.
    func openWeb(_ url: URL)
    /// A local file inside the project (symlinks resolved), at `line` when the link names one.
    func openInEditor(_ fileURL: URL, line: TerminalFileLine?)
    /// A local file outside the project, or with no project (symlinks resolved).
    func revealInFinder(_ fileURL: URL)
    /// An existing folder (symlinks resolved, never a package): its contents are shown in a Finder window.
    func openFolder(_ folderURL: URL)
    /// A printed image path (G11): to be shown in Kite's image viewer or Quick Look, never launched. `fileExists` is
    /// false when nothing was found where it points (the viewer says so).
    func openImage(_ fileURL: URL, fileExists: Bool, action: TerminalImageRequest.Action)
}
