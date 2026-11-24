import Foundation

/// OSC dispatch (TE-SEQ-28 … -34, -38; brief T7 round B). The payload is `Ps ; Pt` with `Ps` decimal:
/// - 0, 2: title (sanitized by `OSCTitleSanitizer`; one that sanitizes to empty is ignored and the title stays);
///   1 (icon name): ignored.
/// - 7: working directory; 8: hyperlinks; 10/11/12 `?`: colour reports; 52: clipboard (see their files).
/// - 104, 110, 111, 112: handled with no effect (no colour can be set, so there is nothing to reset).
/// - 133: shell marks on the cursor's row; 633: queued for the host (`TerminalScreen+ShellIntegration`).
/// - 9 and 777: queued for the host, which parses them into agent signals (`TerminalScreen+AgentSignals`).
/// - `OSCNumber.ignored` (other xterm colour commands, 1337): ignored, never a reply.
/// - Any other number, or a payload without a number: unhandled.
extension TerminalScreen {
    mutating func dispatchOSC(_ string: OSCString) -> SequenceOutcome {
        guard let command = OSCCommand(payload: string.payload) else {
            return .unhandled
        }
        switch command.number {
        case OSCNumber.iconAndTitle, OSCNumber.title:
            return setTitle(command.text)
        case OSCNumber.workingDirectory:
            return setWorkingDirectory(command.argument)
        case OSCNumber.hyperlink:
            return applyHyperlink(command.argument)
        case OSCNumber.foreground ... OSCNumber.cursorColor:
            return reportDynamicColors(command, terminator: string.terminator)
        case OSCNumber.clipboard:
            return applyClipboard(command)
        case OSCNumber.iconName:
            return .ignored
        case OSCNumber.semanticPrompt:
            return applySemanticPrompt(command.argument)
        case OSCNumber.shellIntegration:
            return queueShellIntegration(command.argument)
        case OSCNumber.notification, OSCNumber.notify:
            return queueAgentPayload(number: command.number, argument: command.argument)
        default:
            if OSCNumber.resets.contains(command.number) {
                return .handled
            }
            return OSCNumber.ignored.contains(command.number) ? .ignored : .unhandled
        }
    }

    /// OSC 0 / 2: sets the sanitized title; a title that sanitizes to empty is ignored.
    private mutating func setTitle(_ text: String) -> SequenceOutcome {
        let title = OSCTitleSanitizer.sanitize(text)
        guard !title.isEmpty else {
            return .ignored
        }
        host.setTitle(title)
        return .handled
    }

    /// XTWINOPS `CSI 22 ; Ps t` (push) and `CSI 23 ; Ps t` (pop), TE-SEQ-26. `Ps` 0, 2 or absent acts on the window
    /// title; 1 (icon name) is handled with no effect; any other `Ps` is ignored.
    mutating func applyTitleStack(_ sequence: CSISequence) -> SequenceOutcome {
        let target = sequence.value(at: 1) ?? Self.titleStackBoth
        switch target {
        case Self.titleStackBoth, Self.titleStackWindow:
            if sequence.value(at: 0) == ScreenByte.titlePush {
                host.pushTitle()
            } else {
                host.popTitle()
            }
            return .handled
        case Self.titleStackIcon:
            return .handled
        default:
            return .ignored
        }
    }

    /// XTWINOPS 22/23 targets (xterm `ctlseqs`): 0 icon and window title, 1 icon name, 2 window title.
    private static let titleStackBoth = 0
    private static let titleStackIcon = 1
    private static let titleStackWindow = 2
}
