import AppKit
import SwiftUI

/// Publishes the system's Reduce Transparency setting as `\.reducesTransparency`: read when the window content is
/// built and again on every accessibility display change (`accessibilityDisplayOptionsDidChangeNotification`), so
/// turning it on or off in System Settings switches the glass to its flat colour live.
struct ReduceTransparencyModifier: ViewModifier {
    @State private var reducesTransparency = Self.systemValue

    func body(content: Content) -> some View {
        content
            .environment(\.reducesTransparency, reducesTransparency)
            .onReceive(NSWorkspace.shared.notificationCenter.publisher(
                for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification
            )) { _ in
                reducesTransparency = Self.systemValue
            }
    }

    private static var systemValue: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }
}
