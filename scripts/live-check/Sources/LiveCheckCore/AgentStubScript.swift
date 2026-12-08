import Foundation

/// The text of a stub script (bash 3.2 compatible). It prints the kind's banner, sets an idle title, then loops once a
/// second (`read -t 1`, a builtin) until the time limit: Escape quits (as Claude's trust question does), ⌃C once warns
/// and twice quits (as the real tools do), and a new line in its cue file acts (`echo`: every key read is printed;
/// `paste`: bracketed paste on, with its start, end and line breaks marked).
/// `--version` prints a version and ends. It runs only shell builtins, plus `sleep 1` when its input is closed (so it
/// never spins) and, for a usage cue, the status line Kite gave it (`AgentStubUsage`: `plutil`, `date`, `sh`); it opens
/// no socket and writes nothing itself. `read -s -n 1` sets the tty non-canonical, so it never reads as a password
/// prompt (FR-TERM-88).
public enum AgentStubScript {
    /// Printed when the stub ends (quit cue, Escape, second ⌃C).
    public static let exitLine = "Stub session ended."
    /// Printed after the first ⌃C.
    public static let interruptLine = "Press Ctrl-C again to exit"
    /// Printed by the `wait` cue, with a bell: the "needs you" moment.
    public static let waitLine = "Do you want to proceed? (stub permission question)"
    /// Printed by the `busy` and `idle` cues.
    public static let busyLine = "⏺ Working… (stub)"
    public static let idleLine = "> (stub is idle)"
    /// Printed for a Return read while the `echo` cue is on.
    public static let returnMark = "[stub read Return]"
    /// Printed while the `paste` cue is on: a bracketed paste's start and end, and a line break inside the paste.
    public static let pasteStartMark = "[stub paste start]"
    public static let pasteEndMark = "[stub paste end]"
    public static let pasteLineBreakMark = "[stub paste line break]"
    /// Printed when the `paste` cue acts (bracketed paste is on from then).
    public static let pasteModeLine = "[stub paste mode on]"
    /// Printed when the time limit ends the stub.
    public static let limitLine = "live-check stub: time limit reached"
    /// The only external program the script may run (when stdin is closed).
    public static let allowedExternalProgram = "sleep"

    public static func text(kind: AgentStubKind, layout: AgentStubLayout, limitSeconds: Int) -> String {
        let lines = header(kind: kind, layout: layout, limitSeconds: limitSeconds) + loop(kind: kind)
        return lines.joined(separator: "\n") + "\n"
    }

    private static func header(kind: AgentStubKind, layout: AgentStubLayout, limitSeconds: Int) -> [String] {
        let banner = kind.banner.map { "'\($0)'" }.joined(separator: " ")
        return [
            "#!\(layout.interpreter(kind).path)",
            "# Kite live-check stub of `\(kind.program)` (brief LC2-p1). Not the real tool: builtins only, no network.",
            "if [ \"$1\" = \"--version\" ]; then printf '%s\\n' '\(AgentStubUsage.version)'; exit 0; fi",
            "settings=",
            "if [ \"$1\" = \"--settings\" ]; then settings=$2; shift 2; fi",
            "name=session",
            "if [ \"$1\" = \"--name\" ] && [ -n \"$2\" ]; then name=$2; fi",
            "cue_file='\(layout.control.path)'/\"$name\".\(AgentStubLayout.cueExtension)",
            "limit=\(limitSeconds)",
            "armed=",
            "last=",
            "echoing=",
            "pasting=",
            "inpaste=",
            "title() { printf '\\033]0;%s\\007' \"$1\"; }",
            "finish() { printf '\\n%s\\n' '\(exitLine)'; exit 0; }",
            "on_interrupt() {",
            "  if [ -n \"$armed\" ]; then finish; fi",
            "  armed=1",
            "  printf '\\n%s\\n' '\(interruptLine)'",
            "}",
            "trap on_interrupt INT",
        ] + AgentStubUsage.function + [
            "printf '%s\\n' \(banner)",
            "title \"\(titleWord(kind, busy: false))\"",
            "started=$SECONDS",
        ]
    }

    /// Each turn reads the cue file first, then one key: a cue written before the stub started (HUB.dash's `echo`)
    /// applies before the first key, so no typed character goes by unechoed (live0110 fix run: "bout alder's…").
    private static func loop(kind: AgentStubKind) -> [String] {
        [
            "while [ $((SECONDS - started)) -lt \"$limit\" ]; do",
            "  if [ -r \"$cue_file\" ]; then",
            "    sequence=; cue=",
            "    read -r sequence cue < \"$cue_file\"",
            "    if [ -n \"$sequence\" ] && [ \"$sequence\" != \"$last\" ]; then",
            "      last=$sequence",
            "      case $cue in",
            "        \(AgentStubCue.busy.rawValue)) title \"\(titleWord(kind, busy: true))\"; "
                + "printf '%s\\n' '\(busyLine)' ;;",
            "        \(AgentStubCue.idle.rawValue)) title \"\(titleWord(kind, busy: false))\"; "
                + "printf '%s\\n' '\(idleLine)' ;;",
            "        \(AgentStubCue.wait.rawValue)) title \"\(titleWord(kind, busy: false))\"; "
                + "printf '%s\\n' '\(waitLine)'; printf '\\a' ;;",
            "        \(AgentStubCue.quit.rawValue)) finish ;;",
            "        \(AgentStubCue.echo.rawValue)) echoing=1 ;;",
            "        \(AgentStubCue.paste.rawValue)) echoing=1; pasting=1; printf '\\033[?2004h'; "
                + "printf '%s\\n' '\(pasteModeLine)' ;;",
        ] + AgentStubUsage.cueLines + [
            "      esac",
            "    fi",
            "  fi",
            "  key=",
            "  IFS= read -r -s -n 1 -t 1 key",
            "  status=$?",
            "  if [ \"$status\" -eq 0 ] && [ \"$key\" = $'\\e' ]; then",
            "    if [ -z \"$pasting\" ]; then finish; fi",
            "    rest=",
            "    IFS= read -r -s -n 5 -t 1 rest",
            "    case $rest in",
            "      '[200~') inpaste=1; printf '\\n%s\\n' '\(pasteStartMark)'; continue ;;",
            "      '[201~') inpaste=; printf '\\n%s\\n' '\(pasteEndMark)'; continue ;;",
            "      *) finish ;;",
            "    esac",
            "  fi",
            "  if [ \"$status\" -eq 0 ] && [ -n \"$echoing\" ]; then",
            "    if [ -z \"$key\" ] && [ -n \"$inpaste\" ]; then printf '\\n%s\\n' '\(pasteLineBreakMark)';",
            "    elif [ -z \"$key\" ]; then printf '\\n%s\\n' '\(returnMark)'; else printf '%s' \"$key\"; fi",
            "  fi",
            "  if [ \"$status\" -eq 1 ]; then \(allowedExternalProgram) 1; fi",
            "done",
            "printf '%s\\n' '\(limitLine)'",
            "exit 0",
        ]
    }

    /// The title with the shell variable for the name (`◐ $name`, `✳ $name`, or `$name` for idle Codex).
    static func titleWord(_ kind: AgentStubKind, busy: Bool) -> String {
        kind.title(name: "$name", busy: busy)
    }
}
