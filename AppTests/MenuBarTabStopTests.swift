import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The menu bar panel with macOS keyboard navigation: one Tab moves by one session row, ⇧Tab back by one, and Space and
/// Return open the row that has the focus. The setting is on inside this test only: `NSApplication`'s answer is
/// replaced and the key is set in the arguments domain of this process's `UserDefaults` (never written to disk), both
/// put back after it; the Mac's setting stays as it is.
@MainActor
@Suite(.serialized)
struct MenuBarTabStopTests {
    private static let keySettle: Duration = .milliseconds(120)

    /// The rows the panel opened.
    @MainActor private final class Recorder {
        var opened: [UUID] = []

        /// Their places in `rows`, oldest first; forgets them.
        func take(_ rows: [UUID]) -> [Int] {
            defer { opened = [] }
            return opened.map { rows.firstIndex(of: $0) ?? -1 }
        }
    }

    @Test func oneTabPerSessionRow() async throws {
        let getter = try #require(class_getInstanceMethod(
            NSApplication.self, #selector(getter: NSApplication.isFullKeyboardAccessEnabled)
        ))
        let isOn: @convention(block) (AnyObject) -> Bool = { _ in true }
        let before = method_setImplementation(getter, imp_implementationWithBlock(isOn))
        defer { method_setImplementation(getter, before) }
        let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        UserDefaults.standard.setVolatileDomain(
            arguments.merging(["AppleKeyboardUIMode": 2]) { $1 }, forName: UserDefaults.argumentDomain
        )
        defer { UserDefaults.standard.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain) }
        try #require(NSApplication.shared.isFullKeyboardAccessEnabled, "keyboard navigation is on in this process")

        let fixture = MenuBarPanelFixture(state: .many)
        let rows = fixture.viewModel.snapshot.rows.map(\.id)
        try #require(rows.count > 3)
        let recorder = Recorder()
        var actions = MenuBarSessionsActions.none
        actions.open = { recorder.opened.append($0.id) }
        let view = MenuBarSessionsView(viewModel: fixture.viewModel, actions: actions, appName: "Kite")
            .appTheme(TextSizeSnapshotTests.theme(.medium))
        let window = SnapshotRenderer.window(
            with: view, appearance: .aqua, size: NSHostingView(rootView: view).fittingSize
        )
        defer { window.close() }
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await walkTabRing(rows, in: window, recorder: recorder)
    }

    // MARK: Private

    /// Tab through `rows` (Return and Space open each), then ⇧Tab back (Space opens each).
    private func walkTabRing(_ rows: [UUID], in window: NSWindow, recorder: Recorder) async throws {
        for index in rows.indices {
            window.selectNextKeyView(nil) // Tab.
            try await Task.sleep(for: Self.keySettle)
            try await press(.return, in: window)
            try await press(.space, in: window)
            #expect(recorder.take(rows) == [index, index], "Tab to row \(index), Return, Space")
        }
        for index in rows.indices.reversed().dropFirst() {
            window.selectPreviousKeyView(nil) // ⇧Tab.
            try await Task.sleep(for: Self.keySettle)
            try await press(.space, in: window)
            #expect(recorder.take(rows) == [index], "⇧Tab to row \(index), Space")
        }
    }

    private func press(_ key: KeyEquivalent, in window: NSWindow) async throws {
        try window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(key: key.character, modifiers: [])))
        try await Task.sleep(for: Self.keySettle)
    }
}
