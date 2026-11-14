import SwiftUI

/// Settings > Terminal (Floating Glass spec §2): the terminal theme ("Match app theme" or a theme), the font family
/// and size; the cursor (`TerminalCursorSettingsSection`: shape, blink); a live preview drawn in the chosen font,
/// cursor shape and the effective terminal theme; then the Kite terminal section (`TerminalEngineSettingsSection`:
/// engine, Option as Meta, scrollback), then the Behaviour section
/// (`TerminalBehaviorSettingsSection`: Shift-Return new line, folder of new tabs, copy on select).
struct TerminalSettingsView: View {
    @Bindable var viewModel: TerminalSettingsViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        SettingsPane {
            SettingsGroup(title: Text("settings.terminal.group.font", tableName: "Settings")) {
                SettingsRow(title: Text("settings.terminal.theme", tableName: "Settings")) {
                    themePicker
                }
                SettingsRowDivider()
                SettingsRow(title: Text("settings.terminal.font", tableName: "Settings")) {
                    fontPicker
                }
                SettingsRowDivider()
                sizeRow
            }
            TerminalCursorSettingsSection(viewModel: viewModel)
            SettingsGroup(title: Text("settings.terminal.preview", tableName: "Settings")) {
                TerminalPreviewView(
                    theme: viewModel.previewTheme,
                    fontName: viewModel.previewFontName,
                    fontSize: viewModel.fontSize,
                    cursorShape: viewModel.cursorShape
                )
                .padding(scale.length(Layout.themeSwatchBoxPadding))
            }
            TerminalEngineSettingsSection()
            TerminalBehaviorSettingsSection()
        }
        .onAppear {
            viewModel.loadFonts()
        }
    }

    private var themePicker: some View {
        Picker(selection: $viewModel.themeChoice) {
            ForEach(TerminalThemeChoice.allChoices, id: \.self) { choice in
                switch choice {
                case .matchAppTheme:
                    Text("settings.terminal.theme.matchApp", tableName: "Settings").tag(choice)
                    Divider()
                case let .theme(theme):
                    Text(theme.displayNameKey, tableName: ThemeID.nameTable).tag(choice)
                }
            }
        } label: {
            Text("settings.terminal.theme", tableName: "Settings")
        }
        .labelsHidden()
        .settingsControl(.terminalTheme)
    }

    private var fontPicker: some View {
        Picker(selection: $viewModel.fontName) {
            ForEach(viewModel.fontOptions) { option in
                if let familyName = option.familyName {
                    Text(verbatim: familyName).tag(option.fontName)
                } else {
                    Text("settings.terminal.font.system", tableName: "Settings").tag(option.fontName)
                }
            }
        } label: {
            Text("settings.terminal.font", tableName: "Settings")
        }
        .labelsHidden()
        .settingsControl(.terminalFont)
    }

    private var sizeRow: some View {
        let title = Text("settings.terminal.size", tableName: "Settings")
        let size = viewModel.fontSizeText(locale: locale)
        let value = Text("settings.terminal.size.value \(size)", tableName: "Settings")
        return SettingsRow(title: title) {
            HStack(spacing: scale.length(Layout.settingsStepperGap)) {
                value
                    .uiFont(Typography.settingsRowTitle)
                    .monospacedDigit()
                Stepper(value: $viewModel.fontSize, in: viewModel.fontSizeRange, step: Limits.fontSizeStepperStep) {
                    title
                }
                .labelsHidden()
                .settingsControl(.terminalFontSize)
                .accessibilityLabel(title)
                .accessibilityValue(value)
            }
        }
    }
}
