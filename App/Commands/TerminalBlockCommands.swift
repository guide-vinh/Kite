import CoreKit
import SwiftUI

/// The terminal's command-block items (brief 49 Peer 4, FR-TERM-22/23/27), acting on the key window's focused terminal
/// (`TerminalTabsViewModel+CommandBlocks`):
/// - Edit: Clear Terminal (⌘K), Copy Clean (⌥⌘C, step 50 A11), Select Output of Last Command, Copy Output of Last
///   Command (no keys);
/// - View: Previous Prompt (⌘↑), Next Prompt (⌘↓), Previous Agent Turn (⌥⌘↑), Next Agent Turn (⌥⌘↓, G7: disabled on a
///   session without agent-turn marks, `TerminalAgentTurnAvailability`); Scroll Page Up (⌘PgUp), Scroll Page Down
///   (⌘PgDn), Scroll to Top (⌘Home), Scroll to Bottom (⌘End) (KX-03), disabled also while the focused terminal shows
///   the alternate screen, which has no scrollback (`TerminalScrollbackAvailability`); Open Last Image in Terminal
///   Output (⌥⌘I, G11).
///
/// The keyed items are `.terminal` shortcuts (`ShortcutContext`): enabled exactly while a terminal has keyboard focus,
/// so the menu takes ⌘↑ ⌘↓ ⌘K before the terminal view and the running program never receives them (plan 49 §7.4);
/// with the editor or the tree focused they are disabled and the key keeps its usual meaning there.
/// Without prompt marks a prompt item stays enabled for that reason and does nothing; its help tag says why
/// ("Needs shell integration (zsh)"). The output items have no key and are disabled without marks, with that tag.
/// Search Everywhere's Actions tab lists all five from the menu.
///
/// Placement: Edit after the pasteboard group; View in a `before: .toolbar` group declared between
/// `EditorViewCommands` and `ToolWindowCommands` in `KiteApp` (later groups show higher), so it sits under Tool
/// Windows and above Soft Wrap.
struct TerminalBlockCommands: Commands {
    /// The current keymap (passed by value so a new preset rebuilds the items' key equivalents).
    let keymap: Keymap
    @FocusedValue(\.terminalTabs) private var terminal: TerminalTabsViewModel?
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        let availability = terminal?.commandBlockAvailability ?? .noFocus
        CommandGroup(after: .pasteboard) {
            Divider()
            Button {
                terminal?.clearFocusedTerminal()
            } label: {
                Text("terminal.menu.clearTerminal", tableName: "Terminal")
            }
            .keyboardShortcut(keymap.shortcut(for: .clearTerminal))
            .disabled(!availability.hasFocus)
            .help(availability.reasonWithoutFocus() ?? "")
            copyCleanItem(availability)
            Button {
                terminal?.selectLastCommandOutput()
            } label: {
                Text("terminal.menu.selectLastOutput", tableName: "Terminal")
            }
            .disabled(!availability.hasPromptMarks)
            .help(availability.reasonWithoutMarks() ?? "")
            Button {
                workspace?.copyLastTerminalOutput()
            } label: {
                Text("terminal.menu.copyLastOutput", tableName: "Terminal")
            }
            .disabled(!availability.hasPromptMarks)
            .help(availability.reasonWithoutMarks() ?? "")
        }
        CommandGroup(before: .toolbar) {
            promptItem(.previous)
            promptItem(.next)
            agentTurnItem(.previous)
            agentTurnItem(.next)
            Divider()
            ForEach(TerminalScrollbackMove.allCases, id: \.self) { move in
                scrollbackItem(move)
            }
            Divider()
            openLastImageItem
            toggleChatItem
        }
    }

    /// Copy Clean: needs a focused terminal; without a selection it does nothing (the views' own items validate it).
    private func copyCleanItem(_ availability: TerminalCommandBlockAvailability) -> some View {
        Button {
            terminal?.copyCleanFocusedTerminal()
        } label: {
            Text("terminal.menu.copyClean", tableName: "Terminal")
        }
        .keyboardShortcut(keymap.shortcut(for: .copyClean))
        .disabled(!availability.hasFocus)
        .help(availability.reasonWithoutFocus() ?? "")
    }

    /// G11: the newest image the focused terminal printed, in the image viewer; needs a focused terminal only.
    private var openLastImageItem: some View {
        let availability = terminal?.commandBlockAvailability ?? .noFocus
        return Button {
            workspace?.openLastTerminalImage()
        } label: {
            Text("terminal.menu.openLastImage", tableName: "Terminal")
        }
        .keyboardShortcut(keymap.shortcut(for: .openLastTerminalImage))
        .disabled(!availability.hasFocus)
        .help(availability.reasonWithoutFocus() ?? "")
    }

    /// CHATVIEW: Toggle Chat (⌃⌘C), the key window's acting tab's Chat (TERMTAB: a focused editor-area terminal); a
    /// `.global` key, so it acts with the terminal, the editor or Chat itself focused. Disabled on a tab without Claude
    /// Code (the hint says why) and in a window without Chat.
    private var toggleChatItem: some View {
        let chat = workspace?.chat
        let availability = chat?.actingAvailability ?? .noTab
        return Button {
            chat?.toggleActing()
        } label: {
            Text("chat.menu.toggle", tableName: "Chat")
        }
        .keyboardShortcut(keymap.shortcut(for: .toggleChat))
        .disabled(!availability.isAvailable)
        .help(availability == .notClaudeTab ? ChatText.notAgentTabMessage() : "")
    }

    /// One scrollback item; like the prompt items it acts on the focused terminal and keeps its keyboard focus.
    private func scrollbackItem(_ move: TerminalScrollbackMove) -> some View {
        let availability = terminal?.scrollbackAvailability ?? .noFocus
        return Button {
            terminal?.moveFocusedViewport(move)
        } label: {
            move.menuTitle
        }
        .keyboardShortcut(keymap.shortcut(for: move.shortcutAction))
        .disabled(!availability.isAvailable)
        .help(availability.reason() ?? "")
    }

    /// G7: Previous / Next Agent Turn; disabled without a focused terminal and on a session without agent-turn marks.
    private func agentTurnItem(_ direction: TerminalPromptDirection) -> some View {
        let availability = terminal?.agentTurnAvailability ?? .noFocus
        return Button {
            terminal?.jumpToAgentTurn(direction)
        } label: {
            switch direction {
            case .previous: Text("terminal.menu.previousAgentTurn", tableName: "Terminal")
            case .next: Text("terminal.menu.nextAgentTurn", tableName: "Terminal")
            }
        }
        .keyboardShortcut(
            keymap.shortcut(for: direction == .previous ? .jumpToPreviousAgentTurn : .jumpToNextAgentTurn)
        )
        .disabled(!availability.isAvailable)
        .help(availability.reason() ?? "")
    }

    private func promptItem(_ direction: TerminalPromptDirection) -> some View {
        let availability = terminal?.commandBlockAvailability ?? .noFocus
        return Button {
            terminal?.jumpToPrompt(direction)
        } label: {
            switch direction {
            case .previous: Text("terminal.menu.previousPrompt", tableName: "Terminal")
            case .next: Text("terminal.menu.nextPrompt", tableName: "Terminal")
            }
        }
        .keyboardShortcut(keymap.shortcut(for: direction == .previous ? .jumpToPreviousPrompt : .jumpToNextPrompt))
        .disabled(!availability.hasFocus)
        .help(availability.reasonWithoutMarks() ?? "")
    }
}
