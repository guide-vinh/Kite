import SwiftUI

/// The one place where keyboard shortcuts are defined. Menus and views read them only from the current `Keymap`
/// (`KeymapSettingsViewModel.keymap`), which this registry builds for each preset.
///
/// Each preset is an exhaustive switch over `ShortcutAction` (`jetBrainsShortcut(for:)`,
/// `kiteClassicShortcut(for:)`), so a new action does not compile until both presets decide its key (or `nil`). The
/// keys are immutable constants with the reason each was chosen; keys both presets share are defined once, below.
/// Where a key acts (`ShortcutContext`) is a property of the action, the same in every preset.
enum ShortcutRegistry {
    /// The keymap of `preset`, built once.
    static func keymap(for preset: KeymapPreset) -> Keymap {
        switch preset {
        case .jetBrains: jetBrainsKeymap
        case .kiteClassic: kiteClassicKeymap
        }
    }

    private static let jetBrainsKeymap = Keymap(preset: .jetBrains, bindings: bindings(jetBrainsShortcut(for:)))
    private static let kiteClassicKeymap = Keymap(
        preset: .kiteClassic, bindings: bindings(kiteClassicShortcut(for:))
    )

    /// One binding per bound action, in `ShortcutAction` order.
    private static func bindings(_ shortcut: (ShortcutAction) -> Shortcut?) -> [ShortcutBinding] {
        ShortcutAction.allCases.compactMap { action in
            shortcut(action).map { ShortcutBinding(action: action, shortcut: $0, context: context(of: action)) }
        }
    }

    /// Where the action's key acts, in every preset.
    static func context(of action: ShortcutAction) -> ShortcutContext {
        switch action {
        case .renameItem, .moveToTrash, .moveToTrashAlternate:
            // The tree list's own keys; Move to Trash's menu item is enabled only with tree focus
            // (`TrashCommandRouter`), so its ⌘⌫ never acts elsewhere.
            .fileTree
        case .selectNextTabAlternate, .selectPreviousTabAlternate, .deleteLine:
            .editor // `EditorKeyCommand`s of the focused editor.
        case .stageAll, .unstageAll, .commit:
            .changes // Menu items enabled only with the Changes list's focus (`GitCommands`), and the commit key.
        case .nextDiffHunk, .previousDiffHunk, .stageHunk, .discardHunk:
            .diff // `EditorKeyCommand`s of the focused diff.
        case .jumpToPreviousPrompt, .jumpToNextPrompt, .jumpToPreviousAgentTurn, .jumpToNextAgentTurn, .clearTerminal,
             .copyClean, .scrollbackPageUp, .scrollbackPageDown, .scrollbackTop, .scrollbackBottom,
             .openLastTerminalImage:
            .terminal // Menu items enabled only with a terminal's focus (`TerminalBlockCommands`).
        case .codeFontBigger, .codeFontSmaller, .codeFontActualSize, .selectNextOccurrence, .moveLineUp, .moveLineDown:
            // Step 50 A7: JetBrains ⌃⇧= / ⌃⇧- / ⌃⇧0, ⌃G, ⌥⇧↑ / ⌥⇧↓ have no ⌘; with a terminal focused their items lose
            // the key, so Claude Code and Codex get ⌃_ and ⌃G (`ViewCommands`, `EditorLineCommands`).
            .globalExceptTerminal
        default:
            .global
        }
    }

    // MARK: Fixed and reserved keys

    /// Settings… (⌘,): SwiftUI's Settings scene owns the item and its key; listed in Settings → Keymap as fixed.
    static let settings = Shortcut(key: ",", modifiers: [.command])

    /// Keys the system or the standard menus own; no preset may bind them (`Keymap.conflicts()`): Quit, Hide, Hide
    /// Others, Minimize, Copy, Paste, Cut, Undo, Redo, Select All, New, Settings, and app switching (⌘⇥). ⌘` / ⇧⌘` are
    /// Kite's Next / Previous Project (CMDBACKTICK), no longer the system's window cycling.
    static let reservedSystemShortcuts: Set<Shortcut> = [
        Shortcut(key: "q", modifiers: [.command]),
        Shortcut(key: "h", modifiers: [.command]),
        Shortcut(key: "h", modifiers: [.option, .command]),
        Shortcut(key: "m", modifiers: [.command]),
        Shortcut(key: "c", modifiers: [.command]),
        Shortcut(key: "v", modifiers: [.command]),
        Shortcut(key: "x", modifiers: [.command]),
        Shortcut(key: "z", modifiers: [.command]),
        Shortcut(key: "z", modifiers: [.shift, .command]),
        selectAll,
        Shortcut(key: "n", modifiers: [.command]),
        settings,
        Shortcut(key: KeyEquivalent.tab.character, modifiers: [.command]),
        Shortcut(key: KeyEquivalent.tab.character, modifiers: [.shift, .command]),
    ]

    /// ⌘A, the system's Select All. The Changes list takes it for its section (`SelectAllKeyCatcher`), as a text field
    /// takes it for its text; it is no action of the keymap.
    static let selectAll = Shortcut(key: "a", modifiers: [.command])

    // MARK: Keys both presets share

    static let openFolder = Shortcut(key: "o", modifiers: [.command])
    /// ⌥⌘O, File > Open File… (FR-PRJ-11), the same in both presets [design choice]: ⌘O stays Open Folder and ⇧⌘O is
    /// JetBrains' Go to File; ⌥⌘O is free in both presets (conflict tests) and not reserved by the system. A menu
    /// item: the terminal declines every key equivalent, so it reaches the menu also from a terminal
    /// (`KeymapKeyDispatchTests`).
    static let openFile = Shortcut(key: "o", modifiers: [.option, .command])
    // ⌘T: free in Kite (project windows disallow window tabbing). See `TerminalCommands`.
    static let newTerminalTab = Shortcut(key: "t", modifiers: [.command])
    /// ⇧⌘T, next to ⌘T: no other Kite item binds it in either preset (`Keymap.conflicts()`), it is not reserved by the
    /// system, and as a menu item it reaches the menu before the terminal.
    static let newAISession = Shortcut(key: "t", modifiers: [.command, .shift])
    /// ⌃⌥⌘T, File > Resume AI Session… (G4, FR-TERM-95), the same in every preset: T beside New AI Session's ⇧⌘T, in
    /// the ⌃⌥⌘ family of the agent keys (⌃⌥⌘A, ⌃⌥⌘R, ⌃⌥⌘S, ⌃⌥⌘N). No other binding of either preset uses it and it is
    /// not reserved; a menu item, so it reaches the menu also from a terminal, which declines every key equivalent.
    static let resumeAISession = Shortcut(key: "t", modifiers: [.control, .option, .command])
    /// ⌃⌥⇧⌘T, File > Resume All AI Sessions (AUTORESUME), the same in every preset: Resume AI Session…'s key with ⇧
    /// for "all". No other binding of either preset uses it and it is not reserved; a menu item, so it reaches the
    /// menu also from a terminal.
    static let resumeAllAISessions = Shortcut(key: "t", modifiers: [.control, .option, .shift, .command])
    /// ⌃⌥⌘H, File > Send to Coordinator… (G9), the same in every preset: H for hub, in the ⌃⌥⌘ family of the agent keys
    /// (⌃⌥⌘A coordinator, ⌃⌥⌘T resume). ⌘H and ⌥⌘H (Hide, Hide Others) are reserved; ⌃⌥⌘H is not, and no other
    /// binding of either preset uses it. A menu item, so it reaches the menu also from a terminal.
    static let sendToCoordinator = Shortcut(key: "h", modifiers: [.control, .option, .command])
    /// ⌃⇧⌘T, File > New AI Session in New Worktree… (G5), the same in every preset: T beside New AI Session's ⇧⌘T, with
    /// ⌃ added for "elsewhere". No other binding of either preset uses it, it is not reserved and macOS has no default
    /// shortcut on it; a menu item, so it reaches the menu also from a terminal, which declines every key equivalent.
    static let newAISessionInWorktree = Shortcut(key: "t", modifiers: [.control, .shift, .command])
    // ⌘W: also the system Close shortcut. The system item is replaced by one routed item, so only one ⌘W
    // menu item exists (see `TerminalCommands`, `CloseCommandRouter`).
    static let closeTerminalTab = Shortcut(key: "w", modifiers: [.command])
    /// ⌥⇧⌘T, File > Reopen Closed Tab (REOPENTAB, ADR 2026-12-11-reopen-closed-tab), the same in both presets. ⇧⌘T,
    /// the browsers' and VS Code's key, stays New AI Session; the T family is ⌘T, ⇧⌘T, ⌃⌘T, ⌃⇧⌘T, ⌃⌥⌘T and ⌃⌥⇧⌘T, and
    /// ⌥⌘T is the system's Show / Hide Toolbar in the View menu. ⌥⇧⌘T: no binding of either preset uses it, it is not
    /// reserved, and macOS has no default shortcut on it (conflict tests). A `.global` menu item: the terminal declines
    /// every key equivalent, so it acts with a terminal focused and never reaches the running program.
    static let reopenClosedTab = Shortcut(key: "t", modifiers: [.option, .shift, .command])
    /// ⇧⌘H, Command History… (FR-TERM-21), the same in both presets [design choice]: free in both (conflict tests);
    /// never ⌃R, which stays the shell's own history search.
    static let showCommandHistory = Shortcut(key: "h", modifiers: [.command, .shift])
    // ⌘↑ / ⌘↓, Previous / Next Prompt (FR-TERM-22, plan 49 §7.4), and ⌘K, Clear Terminal (FR-TERM-27, Terminal.app's
    // key), the same in both presets: `.terminal` menu items, enabled only while a terminal has focus, so the editor
    // keeps ⌘↑ / ⌘↓ (start / end of the document) and the running program never receives them.
    static let jumpToPreviousPrompt = Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.command])
    static let jumpToNextPrompt = Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.command])
    static let clearTerminal = Shortcut(key: "k", modifiers: [.command])
    /// ⌥⌘C, Copy Clean (step 50 A11), the same in both presets: Copy's key with Option, as iTerm2's other copy items;
    /// free in both presets (conflict tests) and not reserved. A `.terminal` menu item, so with the editor or the tree
    /// focused it is disabled and the key keeps its meaning there.
    static let copyClean = Shortcut(key: "c", modifiers: [.option, .command])
    /// ⌥⌘I, View > Open Last Image in Terminal Output (G11), the same in both presets: I for image, with ⌥⌘ as Copy
    /// Clean. Free in both presets (conflict tests) and not reserved by the system. A `.terminal` menu item, so it acts
    /// only while a terminal has focus and never reaches the program.
    static let openLastTerminalImage = Shortcut(key: "i", modifiers: [.option, .command])
    /// ⌘⌫, as in Finder (and IntelliJ's Delete). The menu item is disabled unless the tree has focus
    /// (`TrashCommandRouter`).
    static let moveToTrash = Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])
    /// ⌘S, the system Save shortcut; the system Save item is gone (`TerminalCommands` replaces `.saveItem`).
    static let save = Shortcut(key: "s", modifiers: [.command])
    /// ⌘F, the system Find shortcut. SwiftUI's Edit menu has no Find item, so `EditorCommands` adds one.
    static let find = Shortcut(key: "f", modifiers: [.command])
    // ⌘G / ⇧⌘G: the system Find Next / Find Previous shortcuts, which SwiftUI's Edit menu does not provide
    // (`EditorCommands` adds them next to Find…).
    static let findNext = Shortcut(key: "g", modifiers: [.command])
    static let findPrevious = Shortcut(key: "g", modifiers: [.command, .shift])
    /// ⌘L: Xcode's and IntelliJ's Go to Line.
    static let goToLine = Shortcut(key: "l", modifiers: [.command])
    // ⇧⌘] / ⇧⌘[, Safari's and Xcode's tab keys (IntelliJ: Select Next / Previous Tab). Disabled unless an editor
    // has focus, so the terminal receives them otherwise.
    static let selectNextTab = Shortcut(key: "]", modifiers: [.command, .shift])
    static let selectPreviousTab = Shortcut(key: "[", modifiers: [.command, .shift])
    // ⌃Tab / ⌃⇧Tab: handled only by the focused editor (never a menu key equivalent).
    static let selectNextTabAlternate = Shortcut(key: KeyEquivalent.tab.character, modifiers: [.control])
    static let selectPreviousTabAlternate = Shortcut(key: KeyEquivalent.tab.character, modifiers: [.control, .shift])
    // ⇧⌘F, VS Code's and IntelliJ's Find in Files; a menu item in the Edit menu, so it reaches the menu before the
    // terminal. Enabled only in a project window.
    static let findInFiles = Shortcut(key: "f", modifiers: [.command, .shift])
    /// ⌘1, IntelliJ's Project tool window and Xcode's first navigator.
    static let showFilesToolWindow = Shortcut(key: "1", modifiers: [.command])
    /// View > Tool Windows > Run (step 47): ⌘4 in both presets.
    static let showRunToolWindow = Shortcut(key: "4", modifiers: [.command])
    /// ⌘3, IntelliJ's Find tool window and Xcode's Find navigator.
    static let showSearchToolWindow = Shortcut(key: "3", modifiers: [.command])
    /// ⌘/, the line-comment key of Xcode, VS Code and IntelliJ.
    static let toggleLineComment = Shortcut(key: "/", modifiers: [.command])
    /// ⌘D, IntelliJ's Duplicate Line or Selection (Xcode's Duplicate).
    static let duplicateLine = Shortcut(key: "d", modifiers: [.command])
    /// ⌃⇧`, IntelliJ's Branches…, in both presets (git spec §1): ⌃` is Kite classic's terminal, ⌘` / ⇧⌘` are the
    /// system's window cycling, so it is free.
    static let branches = Shortcut(key: "`", modifiers: [.control, .shift])
    // ⌥⌘S / ⌥⌘U (git spec §4): free in both presets; ⌘S is Save, and the Git menu's items are disabled unless the
    // Changes
    // list has focus, so the keys reach the terminal and the editor otherwise.
    static let stageAll = Shortcut(key: "s", modifiers: [.option, .command])
    static let unstageAll = Shortcut(key: "u", modifiers: [.option, .command])
    /// ⌘↩ (git spec §6): acts only with focus in the commit field or the Changes list (`ShortcutKeyCatcher`), so the
    /// cards, which use it themselves, and the editor and terminal keep it.
    static let commit = Shortcut(key: KeyEquivalent.return.character, modifiers: [.command])
    // ⌥↓ / ⌥↑ (git spec §7, user decision): in both presets, acting only while a diff has focus (`DiffKeyCommands`).
    static let nextDiffHunk = Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option])
    static let previousDiffHunk = Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option])
    // ⌥S / ⌥⌫ (HUNKS): the current hunk's Stage-or-Unstage and Discard…, acting only while a diff has focus, like ⌥↓.
    static let stageHunk = Shortcut(key: "s", modifiers: [.option])
    static let discardHunk = Shortcut(key: KeyEquivalent.delete.character, modifiers: [.option])
    // Space, ⌫ and ↩ (git spec §4): fixed keys of the focused Changes list alone (`ChangesKeyAction`), like ↑↓.
    // They are no actions of the keymap: ⌫ and ↩ also act in the file tree, and a keymap action owns its key.
    static let toggleStaged = Shortcut(key: KeyEquivalent.space.character, modifiers: [])
    static let discardChanges = Shortcut(key: KeyEquivalent.delete.character, modifiers: [])
    static let openChange = Shortcut(key: KeyEquivalent.return.character, modifiers: [])
    /// ⌃⌘P, Window > Switch Project… (project switcher spec), the same in every preset: unbound in both presets and in
    /// WebStorm's own keymaps (brief 31), ⌘P and ⇧⌘P being Go to File / Find Action; a menu item, so it reaches the
    /// menu
    /// before the terminal, which declines it (`TerminalProjectKeyEquivalentTests`).
    static let switchProject = Shortcut(key: "p", modifiers: [.control, .command])
    /// ⌘` / ⇧⌘`, Window > Next / Previous Project (CMDBACKTICK, PO 2026-12-04), the same in every preset: the key
    /// JetBrains IDEs and VS Code use to move between project windows. Projects share a window through the rail by
    /// default, so the system's window cycling could not reach them; these items take the key and go in rail order,
    /// wrapping around. Menu items, so they reach the menu before the terminal, which declines every key equivalent
    /// (`TerminalProjectKeyEquivalentTests`); no other binding of either preset uses them (⌃` and ⌃⇧` differ).
    static let nextProject = Shortcut(key: "`", modifiers: [.command])
    static let previousProject = Shortcut(key: "`", modifiers: [.shift, .command])
    /// ⌃⌥⌘A, Window > Coordinator (step 52), the same in every preset: A for agent. No other binding of either preset
    /// uses it, it is not reserved, and macOS has no default shortcut on it. A menu item: the terminal declines every
    /// key equivalent, so it reaches the menu also from a terminal (`CoordinatorShortcutTests`).
    static let openCoordinator = Shortcut(key: "a", modifiers: [.control, .option, .command])
    /// ⌃⌥⌘D, Window > Coordinator Dashboard (HUBV2), the same in every preset: D for dashboard, beside the
    /// coordinator's ⌃⌥⌘A. No other binding of either preset uses it (⌘D is Duplicate Line), it is not reserved and
    /// macOS has no default shortcut on it; a menu item, so it reaches the menu also from a terminal, which declines
    /// key equivalents.
    static let toggleCoordinatorDashboard = Shortcut(key: "d", modifiers: [.control, .option, .command])
    /// ⌃⌥⌘R, Git > Review Session Changes (G2, FR-GIT-25), the same in every preset: R for review, next to the
    /// coordinator's ⌃⌥⌘A. No other binding of either preset uses it and it is not reserved; a menu item, so it reaches
    /// the menu also from a terminal, which declines every key equivalent.
    static let reviewSessionChanges = Shortcut(key: "r", modifiers: [.control, .option, .command])
    /// ⌃⌥⌘S, Window > AI Sessions (G3, FR-TERM-91), the same in every preset: S for sessions, in the ⌃⌥⌘ family of
    /// the agent keys (⌃⌥⌘A coordinator, ⌃⌥⌘R review). No other binding of either preset uses it, it is not reserved,
    /// and macOS has no default shortcut on it. A menu item, so it reaches the menu also from a terminal, which
    /// declines
    /// every key equivalent (`SessionsBoardShortcutTests`).
    static let showSessionsBoard = Shortcut(key: "s", modifiers: [.control, .option, .command])
    /// ⌃⌥⌘N, Window > Next Session That Needs You (G3, FR-TERM-92), the same in every preset: N for next, beside
    /// ⌃⌥⌘S. Free in both presets, not reserved; a menu item, so it acts from any project window, terminal focused or
    /// not.
    static let nextSessionNeedingYou = Shortcut(key: "n", modifiers: [.control, .option, .command])
    /// ⌘↩ in the sessions board's card (G3): Review on the selected row. A fixed key of the focused card alone, like
    /// ↑↓, ↩ and Esc there; no keymap action (the card is modal, so it shadows nothing: ⌘↩ commits only in the Changes
    /// list).
    static let sessionsBoardReview = Shortcut(key: KeyEquivalent.return.character, modifiers: [.command])
    /// ⌥⌘1…⌥⌘9, Window > Go to Project N (project rail spec §4), the same in every preset: ⌘1…9 are tool windows and
    /// ⌃1…9 Mission Control's desktops; no other Kite item uses ⌥⌘digit. Like ⌘P they reach the main menu before the
    /// terminal, which declines them (`TerminalProjectKeyEquivalentTests`). ⌘` / ⇧⌘` are Next / Previous Project.
    static func goToProject(_ slot: Int) -> Shortcut {
        Shortcut(key: Character(String(slot)), modifiers: [.option, .command])
    }

    // MARK: Non-character keys (AppKit's function-key characters)

    /// `NSF6FunctionKey` (U+F709).
    static let functionKey6: Character = "\u{F709}"
    /// `NSF12FunctionKey` (U+F70F).
    static let functionKey12: Character = "\u{F70F}"
}
