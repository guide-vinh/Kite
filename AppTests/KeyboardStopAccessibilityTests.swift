import AppKit
@testable import Kite
import SwiftUI
import Testing

/// AUDIT3 BASICS follow-up: the buttons that take the keyboard focus on the Welcome window (Open Folder, a recent
/// project row, More) and the sidebar's chips, the selected one too, are each one accessibility element with the button
/// role and their own label, so a focused one is announced as that button and not as the group around it.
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
        let nodes = Self.nodes(in: window)
        #expect(nodes.contains { $0.role == NSAccessibility.Role.button.rawValue && $0.label == "Open Folder…" })
        #expect(nodes.contains { $0.role == NSAccessibility.Role.button.rawValue && $0.label.hasPrefix("alpha") })
        #expect(nodes.contains { $0.label == String(localized: "welcome.recents.more") })
    }

    @Test func sidebarChipsAreLabelledButtonsSelectedOrNot() async throws {
        let view = SidebarNavigatorView(selection: .constant(.changes), changedFileCount: 2)
        let window = SnapshotRenderer.window(with: view, appearance: .aqua, size: NSSize(width: 260, height: 60))
        defer { window.close() }
        LayoutElementCollector.enableAccessibility()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let buttons = Self.nodes(in: window).filter { $0.role == NSAccessibility.Role.button.rawValue }.map(\.label)
        #expect(buttons.contains("Files"))
        #expect(buttons.contains("Changes (2)"), "the selected chip: \(buttons)")
        #expect(buttons.contains("Run"))
    }

    /// Every SwiftUI accessibility element under the window's content view.
    private static func nodes(in window: NSWindow) -> [AccessibilityNodeInfo] {
        var result: [AccessibilityNodeInfo] = []
        var visited: Set<ObjectIdentifier> = []
        func walk(_ object: NSObject) {
            guard visited.insert(ObjectIdentifier(object)).inserted else { return }
            let children: [Any]
            if let view = object as? NSView {
                children = (view.accessibilityChildren() ?? []) + view.subviews
            } else {
                let info = AccessibilityNodeInfo(node: object)
                result.append(info)
                children = info.children
            }
            for case let child as NSObject in children {
                walk(child)
            }
        }
        if let content = window.contentView {
            walk(content)
        }
        return result
    }
}
