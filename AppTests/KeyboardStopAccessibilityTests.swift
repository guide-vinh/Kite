import AppKit
@testable import Kite
import SwiftUI
import Testing

/// AUDIT3 BASICS follow-up: the buttons that take the keyboard focus on the Welcome window (Open Folder, a recent
/// project row; More stays a menu button) and the sidebar's chips, the selected one too, are each one accessibility
/// element with the button role and their own label, so a focused one is announced as that button and not as the group
/// around it.
@MainActor
@Suite(.serialized)
struct KeyboardStopAccessibilityTests {
    private static let size = NSSize(width: 740, height: 460)

    @Test func welcomeButtonsAreLabelledButtons() async throws {
        let fixture = WorkspaceFixture()
        let recent = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
        fixture.store.set([recent], for: AppSettings.recentProjects)
        let picker = ProjectPickerViewModel(
            store: fixture.store, picker: FakeFolderPicker(), validator: FakeFolderValidator(directories: [recent]),
            appName: "Kite", logger: WorkspaceFixture.logger, restoresOpenProjects: false,
            version: AppVersion(version: "0.6", build: "27"),
            recentBranches: RecentBranchesViewModel(makeService: { nil }, logger: WorkspaceFixture.logger)
        )
        await picker.refreshAvailability()
        let window = SnapshotRenderer.window(with: WelcomeView(viewModel: picker), appearance: .aqua, size: Self.size)
        defer { window.close() }
        LayoutElementCollector.enableAccessibility()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let nodes = AccessibilityNodeWalker.nodes(in: window)
        #expect(nodes.contains { $0.role == NSAccessibility.Role.button.rawValue && $0.label == "Open Folder…" })
        #expect(nodes.contains { $0.role == NSAccessibility.Role.button.rawValue && $0.label.hasPrefix("alpha") })
        // More stays a menu button; AppKit gives it its title (live AX: AXMenuButton "More").
        #expect(nodes.contains { $0.role == "AXMenuButton" })
    }

    @Test func sidebarChipsAreLabelledButtonsSelectedOrNot() async throws {
        let view = SidebarNavigatorView(selection: .constant(.changes), changedFileCount: 2)
        let window = SnapshotRenderer.window(with: view, appearance: .aqua, size: NSSize(width: 260, height: 60))
        defer { window.close() }
        LayoutElementCollector.enableAccessibility()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let buttons = AccessibilityNodeWalker.nodes(in: window)
            .filter { $0.role == NSAccessibility.Role.button.rawValue }.map(\.label)
        #expect(buttons.contains("Files"))
        #expect(buttons.contains("Changes (2)"), "the selected chip: \(buttons)")
        #expect(buttons.contains("Run"))
    }
}
