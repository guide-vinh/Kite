import SwiftUI

/// `.pointerStyle(.columnResize)` on macOS 15 and later; nothing before.
struct ColumnResizePointer: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.pointerStyle(.columnResize)
        } else {
            content
        }
    }
}
