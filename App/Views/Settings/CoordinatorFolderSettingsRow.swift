import SwiftUI

/// Settings > General > AI agents, "Coordinator folder" (step 52): the title, what the coordinator is (HUBINTRO, the
/// introduction's first line), the chosen hub folder (with `~`, cut in the middle when it is too long) or "Not set",
/// then Clear (only while one is set) and Choose…. Laid out as `SettingsRow` with a hint, but the path keeps one line.
struct CoordinatorFolderSettingsRow: View {
    let viewModel: GeneralSettingsViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: scale.length(Layout.settingsRowControlGap)) {
            VStack(alignment: .leading, spacing: scale.length(Layout.settingsSwitchRowTextSpacing)) {
                Text("settings.general.aiAgents.coordinatorFolder", tableName: "Settings")
                    .uiFont(Typography.settingsRowTitle)
                    .foregroundStyle(SettingsRowTextColors.title(in: palette, isEnabled: isEnabled))
                Text("settings.general.aiAgents.coordinatorFolder.hint", tableName: "Settings")
                    .uiFont(Typography.settingsHint)
                    .foregroundStyle(SettingsRowTextColors.hint(in: palette, isEnabled: isEnabled))
                    .fixedSize(horizontal: false, vertical: true)
                path
                    .uiFont(Typography.settingsHint)
                    .foregroundStyle(SettingsRowTextColors.hint(in: palette, isEnabled: isEnabled))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            buttons
                .fixedSize()
        }
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .padding(.vertical, scale.length(Layout.settingsRowVerticalPadding))
        .frame(minHeight: scale.length(Layout.settingsSwitchRowHeight))
        .accessibilityElement(children: .contain)
    }

    private var path: Text {
        guard let display = viewModel.coordinatorFolderDisplayPath else {
            return Text("settings.general.aiAgents.coordinatorFolder.none", tableName: "Settings")
        }
        return Text(verbatim: display)
    }

    private var buttons: some View {
        HStack(spacing: scale.length(Layout.settingsRowButtonGap)) {
            if viewModel.coordinatorFolderDisplayPath != nil {
                Button(action: viewModel.clearCoordinatorFolder) {
                    Text("settings.general.aiAgents.coordinatorFolder.clear", tableName: "Settings")
                }
                .buttonStyle(SecondaryChipButtonStyle())
                .help(Text("settings.general.aiAgents.coordinatorFolder.clear.help", tableName: "Settings"))
            }
            Button {
                Task { await viewModel.chooseCoordinatorFolder() }
            } label: {
                Text("settings.general.aiAgents.coordinatorFolder.choose", tableName: "Settings")
            }
            .buttonStyle(SecondaryChipButtonStyle())
            .help(Text("settings.general.aiAgents.coordinatorFolder.choose.help", tableName: "Settings"))
        }
    }
}
