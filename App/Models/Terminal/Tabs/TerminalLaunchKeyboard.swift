/// Who takes the keyboard when a project's remembered terminals come back at launch (SPLITKEY, ADR
/// 2026-12-14-split-keyboard-after-relaunch): in Split layout the view that had it at quit, read from the project's
/// terminal record (`TerminalTabsRecord.editorHadKeyboard`). Tabs layout keeps PANERESTORE's rules (no panel shows a
/// terminal there).
enum TerminalLaunchKeyboard: Sendable, Equatable {
    /// The shown panel terminal takes the keyboard as it appears: it had it at quit, no editor tab had it, or the
    /// record does not say (none, another format, written by an older build).
    case panelTerminal
    /// The editor's active tab takes it; the restored panel terminal does not on its own.
    case editor

    /// The rule for `record` (the project's record as the last session wrote it) in `layout`.
    static func decide(record: TerminalTabsRecord?, layout: TerminalLayoutMode) -> Self {
        guard layout == .split, let record, TerminalTabsRecord.readableVersions.contains(record.version),
              record.editorHadKeyboard == true
        else {
            return .panelTerminal
        }
        return .editor
    }
}
