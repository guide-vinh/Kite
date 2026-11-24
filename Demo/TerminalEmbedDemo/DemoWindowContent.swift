import SwiftUI
import TerminalUI

/// The demo's window: the terminal with the package default chrome, under two buttons that change its font size live.
struct DemoWindowContent: View {
    @Bindable var terminal: DemoTerminal

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button {
                    terminal.changeFontSize(by: -1)
                } label: {
                    Text("demo.font.smaller", bundle: DemoTerminal.bundle)
                }
                .disabled(!terminal.canMakeTextSmaller)
                Button {
                    terminal.changeFontSize(by: 1)
                } label: {
                    Text("demo.font.larger", bundle: DemoTerminal.bundle)
                }
                .disabled(!terminal.canMakeTextLarger)
            }
            .padding(DemoLayout.toolbarPadding)
            Divider()
            TerminalSurfaceView(surface: terminal.surface, isFocused: $terminal.isFocused)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(minWidth: DemoLayout.windowWidth, minHeight: DemoLayout.windowHeight)
    }
}
