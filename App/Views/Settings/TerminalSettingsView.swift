import SwiftUI

/// Settings > Terminal: the terminal theme ("Match app theme" or a theme), the font family and size, and a live
/// preview drawn in the chosen font and the effective terminal theme.
struct TerminalSettingsView: View {
    @Bindable var viewModel: TerminalSettingsViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        SettingsPane {
            themePicker
            fontPicker
            sizeControl
                .padding(.bottom, Layout.settingsSectionSpacing)
            LabeledContent {
                TerminalPreviewView(
                    theme: viewModel.previewTheme,
                    fontName: viewModel.previewFontName,
                    fontSize: viewModel.fontSize
                )
            } label: {
                Text("settings.terminal.preview", tableName: "Settings")
            }
            TerminalEngineSettingsSection()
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
        .settingsControl(.terminalFont)
    }

    private var sizeControl: some View {
        let size = viewModel.fontSizeText(locale: locale)
        let value = Text("settings.terminal.size.value \(size)", tableName: "Settings")
        return LabeledContent {
            HStack(spacing: Layout.spacingMedium) {
                value
                    .monospacedDigit()
                Stepper(
                    value: $viewModel.fontSize,
                    in: viewModel.fontSizeRange,
                    step: Limits.fontSizeStepperStep
                ) {
                    Text("settings.terminal.size", tableName: "Settings")
                }
                .labelsHidden()
                .settingsControl(.terminalFontSize)
                .accessibilityLabel(Text("settings.terminal.size", tableName: "Settings"))
                .accessibilityValue(value)
            }
        } label: {
            Text("settings.terminal.size", tableName: "Settings")
        }
    }
}
