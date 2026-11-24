import CoreKit
import SwiftUI

/// Settings > Terminal, Cursor group (brief 50 W3): the cursor shape (Block, Bar, Underline) and "Blink cursor". Both
/// engines; every open terminal follows a change at once. The hint says what still wins: a program's own cursor
/// style, and Reduce Motion for the blink.
struct TerminalCursorSettingsSection: View {
    @Bindable var viewModel: TerminalSettingsViewModel

    var body: some View {
        SettingsGroup(title: Text("settings.terminal.cursor", tableName: "Settings")) {
            shapeRow
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: $viewModel.cursorBlinks,
                title: Text("settings.terminal.cursor.blink", tableName: "Settings"),
                hint: Text("settings.terminal.cursor.blink.hint", tableName: "Settings"),
                control: .terminalCursorBlinks
            )
        }
    }

    private var shapeRow: some View {
        let title = Text("settings.terminal.cursor.shape", tableName: "Settings")
        return SettingsRow(title: title, hint: Text("settings.terminal.cursor.shape.hint", tableName: "Settings")) {
            SettingsSegmentedControl(
                selection: $viewModel.cursorShape,
                options: viewModel.cursorShapeChoices,
                title: { Text(Self.title(of: $0), tableName: "Settings") },
                label: title
            )
            .settingsControl(.terminalCursorShape)
        }
    }

    private static func title(of shape: TerminalCursorShape) -> LocalizedStringKey {
        switch shape {
        case .block: "settings.terminal.cursor.shape.block"
        case .bar: "settings.terminal.cursor.shape.bar"
        case .underline: "settings.terminal.cursor.shape.underline"
        }
    }
}
