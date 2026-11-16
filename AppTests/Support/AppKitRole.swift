import AppKit

/// The accessibility role of an AppKit view for the layout audit. A view's typed getter answers for most views
/// (`NSScrollView`, `NSScroller`, `NSStepper`), but a standalone `NSButton` answers `AXUnknown` from both its view
/// and its cell (RV1-P1 hosted run), so the standard controls are named by class as a last resort.
@MainActor
enum AppKitRole {
    /// The role of an element that reports none.
    static let unknown = NSAccessibility.Role.unknown.rawValue

    static func role(of view: NSView) -> String {
        let reported = [view.accessibilityRole(), (view as? NSControl)?.cell?.accessibilityRole()]
            .compactMap(\.self)
            .first { !$0.rawValue.isEmpty && $0 != .unknown }
        return (reported ?? byClass(view))?.rawValue ?? unknown
    }

    private static func byClass(_ view: NSView) -> NSAccessibility.Role? {
        switch view {
        case is NSPopUpButton: .popUpButton
        case is NSButton: .button
        case is NSComboBox: .comboBox
        case let field as NSTextField: field.isEditable ? .textField : .staticText
        case is NSSlider: .slider
        case is NSSegmentedControl: .radioGroup
        default: nil
        }
    }
}
