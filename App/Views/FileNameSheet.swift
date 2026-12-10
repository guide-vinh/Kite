import CoreKit
import SwiftUI

/// The sheet of New File…, New Folder… and Rename…: a title, the folder it works in, the name field, the live
/// validation message, Cancel and the default button (disabled while the name is invalid).
struct FileNameSheet: View {
    let prompt: FileNamePrompt
    /// The typed name (setting it updates the live validation).
    let text: Binding<String>
    let confirm: () -> Void
    let cancel: () -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingLarge)) {
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingXXSmall)) {
                title
                    .uiFont(Typography.headline)
                    .foregroundStyle(palette.label)
                Text("nameSheet.location \(prompt.folder.lastPathComponent)", tableName: "Workspace")
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            FileNameField(prompt: prompt, text: text, submit: confirm)
            if let message = prompt.validationError?.message(locale: locale) {
                Text(verbatim: message)
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            buttons
        }
        .padding(scale.length(Layout.spacingXLarge))
        .frame(width: scale.length(Layout.nameSheetWidth))
    }

    private var title: Text {
        switch prompt.kind {
        case .newFile:
            Text("nameSheet.newFile.title", tableName: "Workspace")
        case .newFolder:
            Text("nameSheet.newFolder.title", tableName: "Workspace")
        case let .rename(item, _):
            Text("nameSheet.rename.title \(item.lastPathComponent)", tableName: "Workspace")
        }
    }

    private var buttons: some View {
        HStack {
            Spacer()
            Button(role: .cancel, action: cancel) {
                Text("nameSheet.cancel", tableName: "Workspace")
            }
            .keyboardShortcut(.cancelAction)
            Button(action: confirm) {
                if case .rename = prompt.kind {
                    Text("nameSheet.rename", tableName: "Workspace")
                } else {
                    Text("nameSheet.create", tableName: "Workspace")
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!prompt.isValid)
        }
    }
}
