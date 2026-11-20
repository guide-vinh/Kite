import CoreKit
import Foundation
@testable import Kite

/// `ProjectWindowsFixture` with a `FileOpenRouter` over it (FR-PRJ-11): a fake inspector (unless a real one is given),
/// a fake file picker and a recording presenter that places projects through the router, as `ProjectWindowPresenter`
/// does.
@MainActor
struct FileOpenFixture {
    /// Places projects with the router and records them (the window it would open, if any).
    @MainActor
    final class Presenter: ProjectPresenting {
        let router: ProjectWindowRouter
        private(set) var presented: [URL] = []
        private(set) var openedWindows: [ProjectWindowID] = []

        init(router: ProjectWindowRouter) {
            self.router = router
        }

        func present(_ project: Project) {
            presented.append(project.url)
            if case let .openWindow(id) = router.place(project.url) {
                openedWindows.append(id)
            }
        }
    }

    let projects: ProjectWindowsFixture
    let files: FileOpenRouter
    let picker = FakeFilePicker()
    let presenter: Presenter

    init(
        inspector: any OpenedFileInspecting = FakeOpenedFileInspector(),
        projects: ProjectWindowsFixture = ProjectWindowsFixture()
    ) {
        self.projects = projects
        presenter = Presenter(router: projects.router)
        files = FileOpenRouter(
            windows: projects.windows, opener: projects.picker, workspaces: projects.workspaces,
            router: projects.router, inspector: inspector, picker: picker, logger: WorkspaceFixture.logger
        )
    }

    /// A window with a view holding `urls` (the last one active) that is the current window.
    func keyWindow(_ urls: [URL]) -> ProjectWindowID {
        let id = projects.window(urls)
        projects.windows.windowBecameKey(id)
        return id
    }

    /// Gives `url` a text in the fake text service, so its tab opens with an editor.
    func setText(_ url: URL) {
        projects.workspace.textFiles.setText("text", at: url, fingerprint: FakeTextFileService.fingerprint(1))
    }

    func workspace(_ url: URL) -> WorkspaceViewModel? {
        projects.workspace(url)
    }

    /// The URLs of the tabs of `project`, in strip order, and the active one.
    func tabs(of project: URL) -> (urls: [URL], active: URL?) {
        let tabs = workspace(project)?.editorTabs
        return (tabs?.tabs.map(\.url) ?? [], tabs?.activeTab?.url)
    }
}
