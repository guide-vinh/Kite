import SwiftUI

/// The Welcome window's root: the Welcome screen (its banner shows the picker's open failures) under the welcome
/// title bar. At launch it first shows the Terms & Conditions until they are accepted (TERMS, `TermsLaunchDialog`; the
/// Welcome screen's content stays hidden under the sheet until then, only the glass shell shows), then
/// reopens the project windows of the previous run (`ProjectWindowsModel.restoreIfNeeded()`, then every window without
/// a view yet) and, when at least one opened, dismisses itself (`ProjectWindowPresenter`).
/// Project windows have their own root, `ProjectWindowView`.
struct RootView: View {
    let viewModel: ProjectPickerViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.projectWindowRouter) private var router
    @Environment(\.terms) private var terms

    var body: some View {
        WelcomeView(viewModel: viewModel, isContentHidden: terms?.needsAcceptance ?? false)
            .ignoresSafeArea() // Under the transparent title bar (full-size content).
            .frame(
                width: scale.length(Layout.welcomeWindowWidth),
                height: Layout.contentFrameHeight(windowHeight: scale.length(Layout.welcomeWindowHeight))
            )
            .windowChrome(.welcome, title: viewModel.windowTitle)
            .background {
                if let terms {
                    TermsLaunchDialog(terms: terms)
                }
            }
            .task {
                guard let router else {
                    return // A render: nothing to restore.
                }
                let presenter = ProjectWindowPresenter(
                    openWindow: openWindow,
                    dismissWindow: dismissWindow,
                    router: router
                )
                presenter.installWindowOpener()
                await terms?.waitUntilAccepted()
                guard !Task.isCancelled else {
                    return
                }
                await router.windows.restoreIfNeeded()
                presenter.open(router.windows.windowsWithoutView)
            }
    }
}
