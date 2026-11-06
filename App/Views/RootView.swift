import SwiftUI

/// The Welcome window's root: the Welcome screen (its banner shows the picker's open failures) under the welcome
/// title bar. At launch it reopens the project windows of the previous run and, when at least one opened, dismisses
/// itself (`ProjectWindowPresenter`). Project windows have their own root, `ProjectWindowView`.
struct RootView: View {
    let viewModel: ProjectPickerViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        WelcomeView(viewModel: viewModel)
            .ignoresSafeArea() // Under the transparent title bar (full-size content).
            .frame(
                width: scale.length(Layout.welcomeWindowWidth),
                height: Layout.contentFrameHeight(windowHeight: scale.length(Layout.welcomeWindowHeight))
            )
            .windowChrome(.welcome, title: viewModel.windowTitle)
            .task {
                let urls = await viewModel.projectsToRestore()
                ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow).present(urls)
            }
    }
}
