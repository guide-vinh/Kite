import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, files `pwl-*`): the real `ProjectWindowView`, in its loading branch and then
/// with the workspace loaded, at the default and the minimum window, light and dark, Medium and Extra Large, hosted as
/// a view list (a stack, as `ProjectWindowViewHostingTests`) and bare. Each state writes a PNG and a layout dump
/// (`WindowLayoutDump`), so two runs on two versions of the view compare by `diff` and by pixels (brief 31, F11).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ProjectWindowLayoutEvidenceTests {
    private enum Host: String, CaseIterable {
        case list
        case bare
    }

    private enum WindowSize: String, CaseIterable {
        case standard
        case minimum
    }

    private struct Case {
        let host: Host
        let size: WindowSize
        let textSize: UITextSize
        let appearance: (name: String, appearance: NSAppearance.Name)

        var name: String {
            "pwl-\(host.rawValue)-\(size.rawValue)-\(textSize.rawValue)"
        }
    }

    /// A window and how to ask its content for its minimum size.
    private struct HostedWindow {
        let window: NSWindow
        let minimumSize: @MainActor () -> NSSize?
    }

    private static var cases: [Case] {
        let textSizes: [UITextSize] = [.medium, .extraLarge]
        let matrix = RenderMatrix(suite: Self.self)
        return Host.allCases.flatMap { host in
            WindowSize.allCases.flatMap { size in
                matrix.sizes(textSizes).flatMap { textSize in
                    matrix.with(size: textSize, in: textSizes).appearances().map {
                        Case(host: host, size: size, textSize: textSize, appearance: $0)
                    }
                }
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func rendersEveryCase() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for item in Self.cases {
            try await render(item, in: directory)
        }
    }

    private func render(_ item: Case, in directory: URL) async throws {
        let root = SnapshotProject.root
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: root)))
        project.fixture.store.set(item.textSize, for: AppSettings.uiTextSize)
        let workspace = try #require(await project.open()) // Fills the tree; the view then claims this workspace.
        let validator = HeldFolderValidator()
        let fixture = ProjectSwitcherFixture(open: [root, ProjectSwitcherFixture.web])
        let appearance = AppearanceSettingsViewModel(
            store: project.fixture.store, appearanceApplier: FakeAppearanceApplier()
        )
        let view = ProjectWindowView(
            url: root, picker: heldPicker(project, validator: validator), workspaces: project.workspaces,
            rail: fixture.rail, projectSwitcher: fixture.viewModel
        ).appTheme(appearance)
        let size = size(of: item, rail: fixture.rail)
        let hosted = switch item.host {
        case .list: host(ZStack { view }, size: size, appearance: item.appearance.appearance)
        case .bare: host(view, size: size, appearance: item.appearance.appearance)
        }
        try await write(hosted, state: "loading", item, in: directory)
        validator.release()
        #expect(await Poll.until { workspace.hostsWindow != nil && workspace.tree.isRootLoaded })
        await project.expandPackages(in: workspace)
        try await write(hosted, state: "workspace", item, in: directory)
        await project.close()
        hosted.window.close()
    }

    private func host(
        _ content: some View, size: NSSize, appearance: NSAppearance.Name
    ) -> HostedWindow {
        let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
        return HostedWindow(window: window) {
            (window.contentViewController as? NSHostingController<AnyView>)?.sizeThatFits(in: .zero)
        }
    }

    private func size(of item: Case, rail: ProjectRailViewModel) -> NSSize {
        switch item.size {
        case .standard:
            SnapshotRenderer.windowSize
        case .minimum:
            NSSize(
                width: rail.windowMinWidth(at: item.textSize.scale),
                height: item.textSize.scale.length(Layout.windowMinHeight)
            )
        }
    }

    private func heldPicker(_ project: SnapshotProject, validator: HeldFolderValidator) -> ProjectPickerViewModel {
        ProjectPickerViewModel(
            store: project.fixture.store, picker: FakeFolderPicker(), validator: validator, appName: "Kite",
            logger: WorkspaceFixture.logger, restoresOpenProjects: false
        )
    }

    private func write(_ hosted: HostedWindow, state: String, _ item: Case, in directory: URL) async throws {
        let name = "\(item.name)-\(state)"
        try await SnapshotRenderer.render(hosted.window, name: name, appearance: item.appearance.name, in: directory)
        let minimum = try #require(hosted.minimumSize())
        let lines = WindowLayoutDump.lines(of: hosted.window) + ["content minimum \(minimum)"]
        try lines.joined(separator: "\n").write(
            to: directory.appending(path: "\(name)-\(item.appearance.name).txt"), atomically: true, encoding: .utf8
        )
    }
}
