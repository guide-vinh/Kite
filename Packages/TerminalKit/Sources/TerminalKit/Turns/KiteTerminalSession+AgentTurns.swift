import CoreKit
import TerminalCore

/// Agent turns on Kite's own terminal (G7, FR-TERM-103/104).
///
/// Each Return / Enter key reaches `noteSubmitKey(_:)` before its bytes are written. When
/// `TerminalAgentTurnRule.armsTurn` holds (a submit, the normal screen, a program other than the shell in the
/// foreground, read with one `tcgetpgrp` at that moment) the engine arms a turn, and the foreground is then read off
/// the main actor by the injected inspector: Claude Code or Codex confirms the turn, anything else cancels it. The
/// window closes after `TerminalKitTiming.agentTurnWindow`. A later key starts a new turn; the tasks of an older one
/// do nothing (`agentTurnGeneration`). Nothing is logged and nothing is written to the PTY.
public extension KiteTerminalSession {
    /// Kite's engine keeps agent-turn marks.
    var supportsAgentTurns: Bool {
        true
    }

    var hasAgentTurns: Bool {
        gridView.hasAgentTurns
    }

    func jumpToAgentTurn(_ direction: TerminalPromptDirection) -> Bool {
        gridView.jumpToAgentTurn(older: direction == .previous)
    }
}

extension KiteTerminalSession {
    /// A Return / Enter key that encoded to `bytes` is about to be sent.
    func noteSubmitKey(_ bytes: [UInt8]) {
        guard state == .running, let terminal else {
            return
        }
        let armed = TerminalAgentTurnRule.armsTurn(
            bytes: bytes, isAlternateScreen: engine.isAlternateScreenActive, foreground: terminal.foregroundOwner
        )
        guard armed, engine.armAgentTurn() else {
            return
        }
        agentTurnGeneration += 1
        let generation = agentTurnGeneration
        let inspector = foregroundInspector
        Task { @MainActor [weak self] in
            let activity = await terminal.foregroundActivity(using: inspector)
            guard let self, agentTurnGeneration == generation else {
                return
            }
            if TerminalAgentTurnRule.keepsTurn(runsAIAgent: activity.runsAIAgent) {
                engine.confirmAgentTurn()
            } else {
                engine.cancelAgentTurn()
            }
        }
        Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: TerminalKitTiming.agentTurnWindow)
            } catch {
                return // Not cancelled by anyone; the session is gone.
            }
            guard let self, agentTurnGeneration == generation else {
                return
            }
            engine.closeAgentTurn()
        }
    }
}
