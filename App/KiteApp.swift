import SwiftUI

@main
struct KiteApp: App {
    @State private var environment = AppEnvironment()

    var body: some Scene {
        Window(environment.appName, id: AppEnvironment.mainWindowID) {
            RootView(viewModel: environment.projectPicker)
                .task {
                    environment.launchTimer.recordFirstWindow()
                    await environment.start()
                }
        }
        .windowChromeToolbarStyle()
        .defaultSize(width: Layout.windowDefaultWidth, height: Layout.windowDefaultHeight)
        .commands {
            ProjectCommands(viewModel: environment.projectPicker)
            TerminalCommands()
        }
    }
}
