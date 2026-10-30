import SwiftUI

/// The Welcome window's root: the Welcome screen (its banner shows the picker's open failures) under the welcome
/// title bar. At launch it reopens the project windows of the previous run and, when at least one opened, dismisses
/// itself (`ProjectWindowPresenter`). Project windows have their own root, `ProjectWindowView`.
struct RootView: View {
    let viewModel: ProjectPickerViewModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        WelcomeView(viewModel: viewModel)
            .frame(minWidth: Layout.windowMinWidth, minHeight: Layout.windowMinHeight)
            .windowChrome(.welcome, title: viewModel.windowTitle)
            .task {
                let urls = await viewModel.projectsToRestore()
                ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow).present(urls)
            }
    }
}
