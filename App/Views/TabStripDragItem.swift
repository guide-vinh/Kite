import AppKit
import UniformTypeIdentifiers

/// What a dragged tab carries (DRAGTABS): its `TabStripDragState.payload(of:)` text as plain data, visible to this
/// process only (`.ownProcess`), so other apps never see the item. Plain data, not text: a terminal or an editor takes
/// dropped text and would type the payload; neither takes plain data. The type alone does not tell a tab drag from
/// other data dragged in: a strip takes a drop only while a tab drag is in flight, and acts only when the payload names
/// the dragged tab (`TabStripDragState.takeDragged(payload:)`).
enum TabStripDragItem {
    /// The type a tab drag carries and the strips register for.
    static let type = UTType.data

    /// The item provider of a drag of `item`.
    static func provider(for item: TabStripDragState.Item) -> NSItemProvider {
        let data = Data(TabStripDragState.payload(of: item).utf8)
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: type.identifier, visibility: .ownProcess) { completion in
            completion(data, nil)
            return nil
        }
        return provider
    }
}
