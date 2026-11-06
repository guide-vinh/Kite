import AppKit
import CoreKit
@testable import Kite
import Testing

/// The popup in the real window: the anchor measured across the sidebar's hosting view, and the one query field keeping
/// the keyboard on every card, so esc and ↩ have an owner.
@MainActor
@Suite(.serialized)
struct BranchPopupWindowTests {
    private static let anchorRepeats = 3

    private func hasFieldFocus(_ window: NSWindow) -> Bool {
        guard let editor = window.firstResponder as? NSTextView else {
            return window.firstResponder is FocusOnAppearTextField
        }
        let delegate: AnyObject? = editor.delegate
        return delegate is FocusOnAppearTextField
    }

    @Test func theCardIsAnchoredUnderTheRealButton() async throws {
        let shot = try #require(await BranchSnapshotWindow(BranchSnapshotWindow.Options()))
        await shot.open()
        let frame = try #require(shot.popup.buttonFrame)
        #expect(frame.height == Layout.branchButtonHeight.base)
        #expect(frame.minX > 0)
        #expect(frame.minY > Layout.titlebarRowHeight, "from the window's top edge, under the traffic lights' row")
        await shot.close()
    }

    /// The frame is read once, when the popup opens: it must be where the button stays. Repeated, because a window
    /// opened a moment ago may still be laying out. Fern, Extra Large is where a render once sat 8 pt right and 15 pt
    /// low.
    @Test(arguments: [ThemeID.fern, .kiteSky], [UITextSize.extraLarge, .medium])
    func theAnchorIsWhereTheButtonStays(theme: ThemeID, size: UITextSize) async throws {
        for _ in 0 ..< Self.anchorRepeats {
            let options = BranchSnapshotWindow.Options(theme: theme, size: size)
            let shot = try #require(await BranchSnapshotWindow(options))
            await shot.open()
            let opened = try #require(shot.popup.buttonFrame)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            let settled = try #require(shot.popup.buttonFrameProvider?())
            #expect(opened == settled, "\(theme) \(size)")
            await shot.close()
        }
    }

    @Test func aHiddenSidebarHasNoAnchor() async throws {
        let shot = try #require(await BranchSnapshotWindow(BranchSnapshotWindow.Options()))
        shot.workspace.toolWindows.hide(.files)
        #expect(await Poll.until { shot.popup.buttonFrameProvider?() == nil })
        await shot.open()
        #expect(shot.popup.isPresented)
        #expect(shot.popup.buttonFrame == nil)
        await shot.close()
    }

    @Test func theFieldKeepsTheKeyboardOnEveryCard() async throws {
        let shot = try #require(await BranchSnapshotWindow(BranchSnapshotWindow.Options()))
        shot.service.setSwitchFailure(.wouldOverwrite(files: ["project.yml"]))
        await shot.open()
        #expect(await Poll.until { hasFieldFocus(shot.window) }, "the list")
        shot.popup.confirm()
        await shot.popup.waitUntilOperationEnds()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(hasFieldFocus(shot.window), "the refused card")
        shot.popup.requestStash()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(hasFieldFocus(shot.window), "the confirmation")
        await shot.close()
    }

    /// Esc as AppKit delivers it to the field's editor, on the refused card: the card closes, nothing is stashed.
    @Test func escapeOnACardReachesTheViewModel() async throws {
        let shot = try #require(await BranchSnapshotWindow(BranchSnapshotWindow.Options()))
        shot.service.setSwitchFailure(.wouldOverwrite(files: ["project.yml"]))
        await shot.open()
        shot.popup.confirm()
        await shot.popup.waitUntilOperationEnds()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let editor = try #require(shot.window.firstResponder as? NSTextView)
        editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(!shot.popup.isPresented)
        #expect(!shot.service.calls.contains(.stashAndSwitch("main")))
        await shot.close()
    }
}
