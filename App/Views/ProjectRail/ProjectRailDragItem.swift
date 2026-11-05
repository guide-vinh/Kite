import AppKit
import UniformTypeIdentifiers

/// What a dragged rail tile carries: the project's canonical path as UTF-8 plain text, a system-declared type (so no
/// Info.plist declaration is needed), visible to this process only (`.ownProcess`), so other apps never see the item.
/// The type alone does not tell a rail drag from text dragged in from elsewhere: the rail's drop delegate accepts a
/// drop only while a rail drag is in flight (`ProjectRailViewModel.draggedProject`), so files or text dropped on the
/// rail while no tile is being dragged do nothing (brief 28b fix round 2).
enum ProjectRailDragItem {
    /// The type the rail's drags carry and its drop target registers for.
    static let type = UTType.utf8PlainText

    /// The item provider of a drag of the project at `url`.
    static func provider(for url: URL) -> NSItemProvider {
        let data = Data(ProjectAvatarColor.pathKey(of: url).utf8)
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: type.identifier, visibility: .ownProcess) { completion in
            completion(data, nil)
            return nil
        }
        return provider
    }
}
