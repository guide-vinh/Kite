import AppKit
import SwiftUI

/// Window menu: Go to Project 1…9 (⌥⌘1…⌥⌘9 in both presets, read from the current keymap), in rail order, 9 being the
/// last project. Each item is titled with its project's name, or "Project N" (disabled) when there is no such project;
/// all are disabled outside a project window. Right after them, Next / Previous Project (⌘` / ⇧⌘`,
/// CMDBACKTICK) step along the rail order, wrapping around. Above them, Switch Project… (⌃⌘P) opens the project quick
/// switcher in the key project window, or closes it; above that, Coordinator (⌃⌥⌘A, step 52) opens the coordinator
/// hub's project and its tab (`CoordinatorLauncher`), also from the Welcome window; the first time it shows the
/// coordinator's introduction instead (HUBINTRO, `CoordinatorIntroViewModel`), in the key project window, else the
/// Welcome window (opened for it). Above it, Coordinator Dashboard (⌃⌥⌘D, HUBV2) shows or hides the dashboard beside
/// the terminal of the hub's window; enabled only there.
///
/// View menu: "Expand Project Rail" / "Collapse Project Rail" (title follows the state; no keyboard shortcut, spec §4),
/// disabled outside a project window.
struct ProjectRailCommands: Commands {
    private static let table = "ProjectRail"

    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset rebuilds the items).
    let keymap: Keymap
    let rail: ProjectRailViewModel
    let switcher: ProjectSwitcherViewModel
    /// Where the switcher's recent projects open (`ProjectWindowRouter`).
    let router: ProjectWindowRouter
    let coordinator: CoordinatorIntroViewModel
    /// Window → Coordinator Dashboard (HUBV2): shows or hides the panel in the hub's window.
    let dashboard: HubDashboardViewModel
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some Commands {
        CommandGroup(after: .sidebar) {
            Button {
                rail.toggleExpanded()
            } label: {
                Text(expandTitleKey, tableName: Self.table)
            }
            .disabled(workspace == nil)
        }
        CommandGroup(after: .windowArrangement) {
            Divider()
            Button {
                if let project = workspace?.project.url, dashboard.dashboardKey(from: project) == .openCoordinator {
                    openCoordinator()
                }
            } label: {
                Text(verbatim: ShortcutAction.toggleCoordinatorDashboard.title())
            }
            .keyboardShortcut(keymap.shortcut(for: .toggleCoordinatorDashboard))
            .disabled(workspace == nil)
            Button {
                openCoordinator()
            } label: {
                Text(verbatim: ShortcutAction.openCoordinator.title())
            }
            .keyboardShortcut(keymap.shortcut(for: .openCoordinator))
            Button {
                toggleSwitcher()
            } label: {
                Text(verbatim: ShortcutAction.switchProject.title())
            }
            .keyboardShortcut(keymap.shortcut(for: .switchProject))
            .disabled(workspace == nil)
            ForEach(ProjectShortcutSlot.all, id: \.self) { slot in
                item(slot: slot)
            }
            cycleItem(.nextProject, direction: .next)
            cycleItem(.previousProject, direction: .previous)
        }
    }

    private func toggleSwitcher() {
        guard let workspace else {
            return
        }
        ProjectSwitcherOpener(
            switcher: switcher, keyWindow: { NSApp.keyWindow }, modalWindow: { NSApp.modalWindow }
        ).toggle(in: workspace, presenter: presenter)
    }

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow, router: router)
    }

    private var expandTitleKey: LocalizedStringKey {
        rail.isExpanded ? "projectRail.command.collapse" : "projectRail.command.expand"
    }

    /// Next / Previous Project (⌘` / ⇧⌘`): one project along the rail, wrapping around; disabled with fewer than two
    /// projects or outside a project window. The key also arrives by physical key code (`ProjectCycleKeyMonitor`).
    /// Window → Coordinator: the Coordinator comes forward, or its introduction shows.
    private func openCoordinator() {
        let (errors, presenter, project) = (workspace?.errors, presenter, workspace?.project.url)
        Task {
            let shown = await coordinator.trigger(presenter: presenter, errors: errors, from: project)
            if shown == .welcome {
                openWindow(id: AppEnvironment.welcomeWindowID)
            }
        }
    }

    private func cycleItem(_ action: ShortcutAction, direction: ProjectCycleDirection) -> some View {
        let current = workspace?.project.url
        return Button {
            if let current {
                rail.goToAdjacentProject(direction, from: current)
            }
        } label: {
            Text(verbatim: action.title())
        }
        .keyboardShortcut(keymap.shortcut(for: action))
        .disabled(current.flatMap { rail.adjacentProjectURL(direction, from: $0) } == nil)
    }

    @ViewBuilder private func item(slot: Int) -> some View {
        if let action = ShortcutAction.goToProject(slot: slot) {
            let target = rail.projectURL(forShortcutIndex: slot)
            Button {
                if let current = workspace?.project.url {
                    rail.goToProject(atShortcutIndex: slot, from: current)
                }
            } label: {
                title(slot: slot, target: target)
            }
            .keyboardShortcut(keymap.shortcut(for: action))
            .disabled(target == nil || workspace == nil)
        }
    }

    private func title(slot: Int, target: URL?) -> Text {
        guard let target else {
            return Text(String(
                localized: "projectRail.command.emptySlot", defaultValue: "Project \(slot)", table: Self.table
            ))
        }
        return Text(verbatim: target.lastPathComponent)
    }
}
