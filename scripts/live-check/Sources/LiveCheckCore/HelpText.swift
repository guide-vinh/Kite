import Foundation

/// `kite-live-check --help`.
public enum HelpText {
    public static let usage = """
    kite-live-check: live checks of Kite on a renamed copy (brief LC1). Never touches com.kite.app.

    USAGE
      kite-live-check prepare --app <Kite.app> [--root <main checkout>]
          Copy the app to <agent folder>/KiteAgentCheck.app, rename the executable and the
          Info.plist (bundle id com.kite.app.agentcheck; Sparkle's SUEnableAutomaticChecks and SUAutomaticallyUpdate
          set NO, SUFeedURL and SUPublicEDKey kept), re-sign ad hoc, verify, check for process conflicts.
      kite-live-check fixtures [--root <main checkout>]
          Recreate <agent folder>/fixtures/ (sample repos and files, neutral names).
      kite-live-check guard-selftest
          Read the real frontmost app and show that the focus guard refuses input (the copy is not running).
      kite-live-check dry-run --app <Kite.app> [--engine kite|swiftterm] [--root <main checkout>]
          prepare + updater-off (the copy's domain seeded as before every launch, Sparkle keys read back off) +
          engine (only with --engine: forced and read back as before every launch) + fixtures + guard-selftest +
          cleanup. Launches nothing, sends no input.
      kite-live-check cleanup [--root <main checkout>]
          Quit the copy by its verified PID (if a PID file exists), delete its preferences, saved state, caches,
          LaunchServices registration and the copy itself.
      kite-live-check run --app <Kite.app> --lock-owner <owner> [--checks A,B,...|terminal] [--evidence <dir>]
                          [--round <name>] [--appearance light|dark] [--engine kite|swiftterm]
                          [--mode focus-safe|classic|background] [--root <main checkout>]
          The live run. Refuses unless <root>/build/heavy.lock/owner equals <owner>. Launches the copy by path,
          runs the checks with guarded input, writes results.md, results.txt, a log, one PNG per check and the
          checks' AX readouts (<id>-ax.txt) to <evidence> (default <root>/build/evidence/<round>/<yyyyMMdd-HHmm>/;
          <round> defaults to LC2, --round LC1 writes LC1's folder), and always cleans up.
          Before every launch the copy's own domain gets updates.checksAutomatically, SUEnableAutomaticChecks and
          SUAutomaticallyUpdate off (Sparkle prefers preferences over Info.plist; never com.kite.app).
          --checks terminal selects the terminal rows (C D G H I L M N O L2.term.pill L2.term.keys; mixable
          with ids). --engine writes terminal.engine ("kite" or "swiftTerm", JSON) into the copy's domain before
          every launch and relaunch and reads it back (a mismatch refuses the launch); checks that set the engine
          themselves (G, H, 43.1, and every Kite-engine session) use it and put it back to it; results.md names it.
          caffeinate -dimsu -w <harness pid> runs for the whole run and is stopped in cleanup.
          --mode focus-safe (the default, brief LC4): nothing is ever activated. The copy is launched and relaunched
          without activating it; read-only checks (V1.updater) run in the background; a check that needs input
          starts only while the copy is frontmost (read fresh) and is QUEUED ("waiting for focus") otherwise, or
          when input is refused part way (the copy is then relaunched fresh). After the first pass the queue is
          polled every 5 s for at most 20 min (lock pauses excluded): whenever a person brings the copy to the
          front, the next queued check runs. A locked screen pauses every check. QUEUED lines exit 2.
          --mode background (LIVEFREE): the person keeps working. Nothing is activated and no event goes through the
          window server: Accessibility actions on the copy's own elements (never AXRaise) run while another app is
          frontmost, and keys and typing go to the copy's Debug-only command channel (launched with
          -KiteLiveCheckHook; Release builds have none) as events made inside the copy. A step that needs the
          pointer or a frontmost copy is refused and the check is NOT RUN "needs idle: …". Screenshots are taken by
          window id while covered (noted: the terminal grid may be blank then). The run logs every time the copy
          came to the front right after one of its steps ("FOCUS TAKEN", should be 0); "focus takes" counts them.
          --mode classic (LC1/LC2): before each implemented check, a copy that is not frontmost is activated once
          (at most 2 times per run);
          if it still is not frontmost, the run waits for it (poll 5 s, at most 10 min, nothing else activated),
          then the check is NOT RUN "copy not frontmost" and counts as a focus loss. A locked screen pauses the run
          (poll 30 s, at most 2 h); a check interrupted by a lock or a focus loss runs again from its start after a
          fresh relaunch (at most 2 times). Only a lock past 2 h makes the remaining checks NOT RUN.
          Any internet socket of the copy's process tree (after each check, and every 10 s during it) stops the
          run at once, naming the remote host:port (exit 4).
      kite-live-check explore --app <Kite.app> --owner <text> [--open <fixture path>]... [--default <key>=<value>]...
                              [--out <file>] [--root <main checkout>]
          Exploration for check authors: no input, no activation. Takes <agent folder>/explore.lock
          (refuses if taken), prepares the copy and the fixtures, writes each --default into the copy's domain
          only (com.kite.app.agentcheck), launches the copy hidden without activating it (--open is refused:
          opening a folder unhides the copy; seed its restore state with --default instead), and writes an Accessibility dump of every
          window and of the whole menu bar (title, enabled, shortcut) plus the window list (id, title, bounds) to
          <file> (default <agent folder>/explore-<yyyyMMdd-HHmmss>.txt). If the copy becomes active
          or visible, or the frontmost app changes, it quits the copy at once and exits 2. Always quits the copy
          and cleans up (also on SIGINT/SIGTERM), then removes the lock.
          --default value types: a prefix bool:, int: or string: forces the type (bool: takes true/false/yes/no/1/0;
          json: takes JSON text and writes it as -data, Kite's JSON-encoded settings format);
          without a prefix, true/false is -bool, a whole number is -int, anything else is -string.
      kite-live-check ax-smoke --app <Kite.app> --owner <text> [--launches 1-20] [--root <main checkout>]
          Background Accessibility smoke (LC8): no input, no activation. Refuses while the screen is locked.
          Takes the explore lock, prepares the copy and the fixtures, then per launch (default 5): stale state
          cleaned, the copy launched without activating it on the in-sync fixture (its window shows), the full
          Accessibility tree asked for (as every launch does), up to 15 s for the rail ("Projects") under the
          project window's projectSlot.host, the frontmost app checked unchanged, the copy force-quit by PID.
          Prints one line per launch and "rail seen through the slot host in N of M"; exit 0 only for M of M.
          Always cleans up, then removes the lock.

    Every launch (run, relaunch, explore, ax-smoke) sets AXEnhancedUserInterface on the copy's application element,
    reads it back and logs it: SwiftUI builds a window's Accessibility tree only once an assistive app asks (LC8).

    <root> defaults to the main checkout, from `git rev-parse --path-format=absolute --git-common-dir`.
    <agent folder> is <system temp folder>/com.kite.app.agentcheck/agent/ (copy, fixtures, stubs, PID file), outside
    the checkout: the copy and anything it opens are refused inside Documents, Desktop or Downloads, where macOS asks
    for access and the copy hangs until someone answers (LC6). Evidence stays under <root>/build/evidence/.

    EXIT STATUS
      0 no check failed   1 a check failed   2 run aborted (focus lost 3 times, safety refusal, copy died,
        or a check NOT RUN because the copy was not frontmost or the screen stayed locked past the pause limit)
      3 setup or usage error   4 the copy's process tree opened an internet socket (the run stopped at once)
    """
}
