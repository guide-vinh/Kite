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
                          [--appearance light|dark] [--root <main checkout>]
          The live run. Refuses unless <root>/build/heavy.lock/owner equals <owner>. Launches the copy by path,
          runs the checks with guarded input, writes results.md, results.txt, a log and one PNG per check to
          <evidence> (default <root>/build/evidence/LC1/<yyyyMMdd-HHmm>/), and always cleans up.

    <root> defaults to the main checkout, from `git rev-parse --path-format=absolute --git-common-dir`.

    EXIT STATUS
      0 no check failed   1 a check failed   2 run aborted (focus lost 3 times, safety refusal, copy died)
      3 setup or usage error
    """
}
