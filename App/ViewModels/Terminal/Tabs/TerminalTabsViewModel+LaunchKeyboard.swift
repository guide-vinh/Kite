import CoreKit
import Foundation

/// The keyboard at launch in Split layout (SPLITKEY, ADR 2026-12-14-split-keyboard-after-relaunch): the view that had
/// it at quit has it again. Every record says whether an editor tab had it (`TerminalTabsRecord.editorHadKeyboard`,
/// from `launchKeyboard.editorHasKeyboard`); when the remembered tabs come back and it did, the restored panel
/// selection does not take the keyboard on its own as it is shown (`launchKeyboard.heldTabID`, read by
/// `mayTakeFocus(tabID:)`), and the workspace gives it to the editor (`launchKeyboard.onEditorKeepsKeyboard`).
/// Otherwise the shown panel terminal takes it, as before.
extension TerminalTabsViewModel {
    /// The rule for this launch, from the record as the last session wrote it. Read before the first tabs settle:
    /// every later write describes this session.
    func rememberedLaunchKeyboard() -> TerminalLaunchKeyboard {
        let record = memory.flatMap { memory in
            TerminalTabsRecord.record(for: projectRoot, in: memory.store.value(for: AppSettings.terminalOpenTabs))
        }
        return TerminalLaunchKeyboard.decide(record: record, layout: layoutMode)
    }

    /// The remembered tabs came back under `rule`: with the editor keeping the keyboard, the panel's selection is held
    /// and the workspace is told.
    func applyLaunchKeyboard(_ rule: TerminalLaunchKeyboard) {
        guard rule == .editor else {
            return
        }
        launchKeyboard.heldTabID = selectedTabID
        launchKeyboard.onEditorKeepsKeyboard?()
    }

    /// Whether tab `id` is held back at launch: it is the held tab, and no move claimed the keyboard for any tab
    /// (a claim decides alone, `focusClaimTabID`).
    func isHeldAtLaunch(_ id: UUID) -> Bool {
        focusClaimTabID == nil && launchKeyboard.heldTabID == id
    }
}
