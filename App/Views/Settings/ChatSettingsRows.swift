import SwiftUI

/// Settings → General, AI agents group (CHATVIEW): "Chat view" (Beside the terminal, the default | In place of the
/// terminal) and "Claude Code folder" (Automatic, or the chosen folder with `~`; Choose… and Reset). The model comes
/// from the environment (set by the Settings scene); without one the rows are not shown.
struct ChatSettingsRows: View {
    @Environment(ChatSettingsViewModel.self) private var viewModel: ChatSettingsViewModel?
    @Environment(\.locale) private var locale
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        if let viewModel {
            SettingsRowDivider()
            layoutRow(viewModel)
            SettingsRowDivider()
            folderRow(viewModel)
        }
    }

    private func layoutRow(_ viewModel: ChatSettingsViewModel) -> some View {
        let title = Text("settings.general.aiAgents.chatView", tableName: "Settings")
        let bundle = LocalizedBundle.bundle(for: locale)
        return SettingsRow(title: title, hint: Text("settings.general.aiAgents.chatView.hint", tableName: "Settings")) {
            SettingsSegmentedControl(
                selection: Bindable(viewModel).layout,
                options: ChatLayout.allCases,
                title: { Text(verbatim: $0.title(bundle: bundle, locale: locale)) },
                label: title
            )
            .settingsControl(.chatLayout)
        }
    }

    /// Laid out like the coordinator folder row: title, hint and the folder (one line, cut in the middle), buttons.
    private func folderRow(_ viewModel: ChatSettingsViewModel) -> some View {
        HStack(spacing: scale.length(Layout.settingsRowControlGap)) {
            VStack(alignment: .leading, spacing: scale.length(Layout.settingsSwitchRowTextSpacing)) {
                Text("settings.general.aiAgents.claudeFolder", tableName: "Settings")
                    .uiFont(Typography.settingsRowTitle)
                    .foregroundStyle(SettingsRowTextColors.title(in: palette, isEnabled: isEnabled))
                Group {
                    Text("settings.general.aiAgents.claudeFolder.hint", tableName: "Settings")
                        .fixedSize(horizontal: false, vertical: true)
                    folder(viewModel)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .uiFont(Typography.settingsHint)
                .foregroundStyle(SettingsRowTextColors.hint(in: palette, isEnabled: isEnabled))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            folderButtons(viewModel)
                .fixedSize()
        }
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .padding(.vertical, scale.length(Layout.settingsRowVerticalPadding))
        .frame(minHeight: scale.length(Layout.settingsSwitchRowHeight))
        .accessibilityElement(children: .contain)
    }

    private func folder(_ viewModel: ChatSettingsViewModel) -> Text {
        guard let path = viewModel.claudeFolderDisplayPath else {
            return Text("settings.general.aiAgents.claudeFolder.automatic", tableName: "Settings")
        }
        return Text(verbatim: path)
    }

    private func folderButtons(_ viewModel: ChatSettingsViewModel) -> some View {
        HStack(spacing: scale.length(Layout.settingsRowButtonGap)) {
            if viewModel.claudeFolderPath != nil {
                Button(action: viewModel.resetClaudeFolder) {
                    Text("settings.general.aiAgents.claudeFolder.reset", tableName: "Settings")
                }
                .buttonStyle(SecondaryChipButtonStyle())
                .help(Text("settings.general.aiAgents.claudeFolder.reset.help", tableName: "Settings"))
            }
            Button {
                Task { await viewModel.chooseClaudeFolder() }
            } label: {
                Text("settings.general.aiAgents.claudeFolder.choose", tableName: "Settings")
            }
            .buttonStyle(SecondaryChipButtonStyle())
            .help(Text("settings.general.aiAgents.claudeFolder.choose.help", tableName: "Settings"))
        }
    }
}
