import AppKit
@testable import Kite
import SwiftUI
import Testing

/// UX1 fix round: a card dismissed before SwiftUI put its field in the window (opened, then a click outside or a key
/// at once, under load) still adds the field for the fade-out. Seen in the full test run: the late field took the
/// keyboard from the terminal the click had just focused, and when the card went the keyboard fell to the window.
/// The field takes the keyboard on joining the window only while its card is still presented
/// (`PopupScrimBehavior.isActive`, `FocusOnAppearTextField.mayTakeFocus`).
@MainActor
@Suite(.serialized)
struct PopupLateFieldFocusTests {
    private static let size = NSSize(width: 400, height: 120)

    private final class FieldModel: QuickOpenFieldModel {
        var query = ""
        func moveSelection(by _: Int) {}
        func confirm() {}
        func dismiss() {}
    }

    /// Whether the hosted card is presented, read live by its scrim behaviour.
    @MainActor
    private final class Presence {
        var isPresented = true
    }

    /// A window whose `holder` has the keyboard, then a card field mounted later (`showsField`), as SwiftUI adds it.
    private struct Host: View {
        let presence: Presence
        let showsField: Bool
        @State private var model = FieldModel()

        var body: some View {
            if showsField {
                QuickOpenField(viewModel: model, placeholder: "", accessibilityLabel: "")
                    .environment(\.popupScrimBehavior, .passesThrough { [presence] in presence.isPresented })
            }
        }
    }

    private func mountField(presented: Bool) async throws -> (window: NSWindow, holder: NSView) {
        let presence = Presence()
        presence.isPresented = presented
        let host = NSHostingView(rootView: Host(presence: presence, showsField: false))
        let holder = FocusableView(frame: NSRect(origin: .zero, size: NSSize(width: 10, height: 10)))
        let window = HostingWindowFactory.makeWindow(with: EmptyView(), size: Self.size)
        let content = try #require(window.contentView)
        host.frame = content.bounds
        content.addSubview(host)
        content.addSubview(holder)
        #expect(window.makeFirstResponder(holder))
        host.rootView = Host(presence: presence, showsField: true) // The field joins the window now.
        _ = await Poll.until(timeout: .seconds(2)) {
            TopRowHarness.firstView(of: FocusOnAppearTextField.self, in: window) != nil
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return (window, holder)
    }

    @Test func aDismissedCardsLateFieldLeavesTheKeyboardWhereItIs() async throws {
        let (window, holder) = try await mountField(presented: false)
        #expect(TopRowHarness.firstView(of: FocusOnAppearTextField.self, in: window) != nil)
        #expect(window.firstResponder === holder, "the late field of a dismissed card did not take the keyboard")
        window.close()
    }

    @Test func aPresentedCardsFieldStillTakesTheKeyboard() async throws {
        let (window, holder) = try await mountField(presented: true)
        #expect(window.firstResponder !== holder)
        let first = window.firstResponder
        #expect((first as? NSTextView)?.isFieldEditor == true || first is FocusOnAppearTextField)
        window.close()
    }
}
