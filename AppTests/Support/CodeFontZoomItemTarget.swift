import AppKit
@testable import Kite

/// Stands in for one of SwiftUI's View > Bigger / Smaller / Actual Size items in a test (a test menu, or the hosted
/// app's real item while a key event is sent): runs the item's action on `appearance` for the target `target()`
/// gives when it fires, the same calls `ViewCommands` makes for the key window's focus
/// (`CodeFontZoomTarget(focusIn:)`). `swap(into:)` makes it the item's target and action and returns the restore.
@MainActor
final class CodeFontZoomItemTarget: NSObject, NSMenuItemValidation {
    enum Action {
        case bigger
        case smaller
        case actualSize
    }

    private let appearance: AppearanceSettingsViewModel
    private let action: Action
    private let target: @MainActor () -> CodeFontZoomTarget
    private(set) var calls = 0

    init(
        _ action: Action = .bigger,
        appearance: AppearanceSettingsViewModel,
        target: @escaping @MainActor () -> CodeFontZoomTarget = { .both }
    ) {
        self.action = action
        self.appearance = appearance
        self.target = target
    }

    @objc func runZoomItem(_: Any?) {
        calls += 1
        switch action {
        case .bigger: appearance.makeCodeFontBigger(for: target())
        case .smaller: appearance.makeCodeFontSmaller(for: target())
        case .actualSize: appearance.resetCodeFontSize(for: target())
        }
    }

    /// Enabled in a test menu that auto-enables; the hosted app's View menu item is enabled by `swap(into:)`.
    func validateMenuItem(_: NSMenuItem) -> Bool {
        true
    }

    /// Makes this the item's target (enabled), returning a closure that puts the real target, action and enabled
    /// state back.
    @discardableResult
    func swap(into item: NSMenuItem) -> () -> Void {
        let (previousTarget, previousAction, isEnabled) = (item.target, item.action, item.isEnabled)
        item.target = self
        item.action = #selector(runZoomItem(_:))
        item.isEnabled = true
        return {
            item.target = previousTarget
            item.action = previousAction
            item.isEnabled = isEnabled
        }
    }
}
