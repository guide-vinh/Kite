import Foundation

/// `kite-live-check --help`.
public enum HelpText {
    public static let usage = """
    kite-live-check: live checks of Kite on a renamed copy (brief LC1). Never touches com.kite.app.

    USAGE
      kite-live-check prepare --app <Kite.app> [--root <main checkout>]
          Copy the app to <root>/build/live-check/agent/KiteAgentCheck.app, rename the executable and the
          Info.plist (bundle id com.kite.app.agentcheck), re-sign ad hoc, verify, check for process conflicts.
      kite-live-check fixtures [--root <main checkout>]
          Recreate <root>/build/live-check/agent/fixtures/ (sample repos and files, neutral names).
      kite-live-check guard-selftest
          Read the real frontmost app and show that the focus guard refuses input (the copy is not running).
      kite-live-check dry-run --app <Kite.app> [--root <main checkout>]
          prepare + fixtures + guard-selftest + cleanup. Launches nothing, sends no input.
      kite-live-check cleanup [--root <main checkout>]
          Quit the copy by its verified PID (if a PID file exists), delete its preferences, saved state, caches,
          LaunchServices registration and the copy itself.
      kite-live-check run --app <Kite.app> --lock-owner <owner> [--checks A,B,...] [--evidence <dir>]
                          [--round <name>] [--appearance light|dark] [--root <main checkout>]
          The live run. Refuses unless <root>/build/heavy.lock/owner equals <owner>. Launches the copy by path,
          runs the checks with guarded input, writes results.md, results.txt, a log, one PNG per check and the
          checks' AX readouts (<id>-ax.txt) to <evidence> (default <root>/build/evidence/<round>/<yyyyMMdd-HHmm>/;
          <round> defaults to LC2, --round LC1 writes LC1's folder), and always cleans up.
          Before each implemented check, a copy that is not frontmost is activated once (at most 2 times per run);
          if it still is not frontmost, the check is NOT RUN "copy not frontmost" and counts as a focus loss.
      kite-live-check explore --app <Kite.app> --owner <text> [--open <fixture path>]... [--default <key>=<value>]...
                              [--out <file>] [--root <main checkout>]
          Exploration for check authors: no input, no activation. Takes <root>/build/live-check/agent/explore.lock
          (refuses if taken), prepares the copy and the fixtures, writes each --default into the copy's domain
          only (com.kite.app.agentcheck), launches the copy hidden without activating it (--open is refused:
          opening a folder unhides the copy; seed its restore state with --default instead), and writes an Accessibility dump of every
          window and of the whole menu bar (title, enabled, shortcut) plus the window list (id, title, bounds) to
          <file> (default <root>/build/live-check/agent/explore-<yyyyMMdd-HHmmss>.txt). If the copy becomes active
          or visible, or the frontmost app changes, it quits the copy at once and exits 2. Always quits the copy
          and cleans up (also on SIGINT/SIGTERM), then removes the lock.
          --default value types: a prefix bool:, int: or string: forces the type (bool: takes true/false/yes/no/1/0;
          json: takes JSON text and writes it as -data, Kite's JSON-encoded settings format);
          without a prefix, true/false is -bool, a whole number is -int, anything else is -string.

    <root> defaults to the main checkout, from `git rev-parse --path-format=absolute --git-common-dir`.

    EXIT STATUS
      0 no check failed   1 a check failed   2 run aborted (focus lost 3 times, safety refusal, copy died,
        screen locked mid-run, or a check NOT RUN because the copy was not frontmost)
      3 setup or usage error
    """
}
