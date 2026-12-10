import CoreKit
import SwiftUI

/// New AI Session's dismissible notice in the terminal panel, with the fallback notice's look: the tool was not found,
/// the Settings value cannot be used, or Resume found the shell busy (G4).
struct TerminalAISessionNoticeView: View {
    let notice: AISessionNotice
    let onDismiss: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        BannerView(
            style: .notice(palette),
            message: message,
            dismiss: LabeledAction(title: Text("terminal.aiSession.dismiss", tableName: "Terminal")) {
                onDismiss()
            }
        )
    }

    private var message: Text {
        switch notice {
        case let .toolNotFound(name):
            Text("terminal.aiSession.notFound \(name)", tableName: "Terminal")
        case let .invalidCommand(error):
            Text(verbatim: error.message(locale: locale))
        case .shellBusy:
            Text("terminal.resume.shellBusy", tableName: "Terminal")
        }
    }
}
