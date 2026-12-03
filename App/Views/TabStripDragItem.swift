import AppKit
import UniformTypeIdentifiers

/// What a dragged tab carries (DRAGTABS): its `TabStripDragState.payload(of:)` text under Kite's own tab-drag type,
/// visible to this process only (`.ownProcess`), so other apps never see the item. Its own type, not text: a terminal
/// or an editor takes dropped text and would type the payload, and a strip shows its insertion line only for an item
/// of this type, so other data dragged over a strip never shows it. The type's identifier is the app's
/// `KITETabDragType` Info.plist key (`$(PRODUCT_BUNDLE_IDENTIFIER).tab-drag`, declared there as exported, conforming
/// to `public.data`).
enum TabStripDragItem {
    /// The Info.plist key naming the type.
    static let infoKey = "KITETabDragType"

    /// The type a tab drag carries and the strips register for.
    static let type = UTType(exportedAs: identifier(in: .main), conformingTo: .data)

    /// The type's identifier: the Info.plist key, else the bundle id (or process name) with `.tab-drag`.
    static func identifier(in bundle: Bundle) -> String {
        if let declared = bundle.object(forInfoDictionaryKey: infoKey) as? String, !declared.isEmpty {
            return declared
        }
        return (bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName) + ".tab-drag"
    }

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
