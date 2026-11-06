import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Step 28 round B (Design 8): the popups' AppKit query field (`QuickOpenField`) takes its font size from the
/// environment's UI text size, and follows a change in place without a new field.
@MainActor
struct QuickOpenFieldScaleTests {
    private static let size = NSSize(width: 400, height: 60)

    @Test func theFieldFontFollowsTheScale() async throws {
        let box = ScaleBox()
        let window = HostingWindowFactory.makeWindow(with: ScaledField(box: box), size: Self.size)
        defer { window.close() }
        let field = try #require(await firstTextField(in: window))
        #expect(field.font?.pointSize == Layout.quickOpenFieldFontSize, "Medium: the base 17 pt")
        box.scale = UITextSize.extraLarge.scale
        #expect(await Poll.until { field.font?.pointSize == 22 }, "Extra Large: 17 × 1.3 = 22.1 → 22")
        box.scale = UITextSize.small.scale
        #expect(await Poll.until { field.font?.pointSize == 15.5 }, "Small: 17 × 0.9 = 15.3 → 15.5")
        let current = await firstTextField(in: window)
        #expect(current === field, "the same field, updated in place")
    }

    private func firstTextField(in window: NSWindow) async -> NSTextField? {
        var found: NSTextField?
        _ = await Poll.until {
            found = window.contentView.flatMap(Self.textField(in:))
            return found != nil
        }
        return found
    }

    private static func textField(in view: NSView) -> NSTextField? {
        if let field = view as? FocusOnAppearTextField {
            return field
        }
        for subview in view.subviews {
            if let field = textField(in: subview) {
                return field
            }
        }
        return nil
    }
}

/// The scale the hosted field reads, changed by the test.
@MainActor @Observable
private final class ScaleBox {
    var scale = UIScale.medium
}

private struct ScaledField: View {
    let box: ScaleBox
    @State private var model = FieldModel()

    var body: some View {
        QuickOpenField(viewModel: model, placeholder: "", accessibilityLabel: "")
            .environment(\.uiScale, box.scale)
    }
}

private final class FieldModel: QuickOpenFieldModel {
    var query = ""
    func moveSelection(by _: Int) {}
    func confirm() {}
    func dismiss() {}
}
