import Foundation

/// The `--dry-run` text: everything the live run would do, without doing any of it.
public enum RunPlan {
    public struct Inputs: Sendable, Equatable {
        public let app: String
        public let goFile: String
        public let goFileExists: Bool
        public let evidence: String
        public let work: String

        public init(app: String, goFile: String, goFileExists: Bool, evidence: String, work: String) {
            self.app = app
            self.goFile = goFile
            self.goFileExists = goFileExists
            self.evidence = evidence
            self.work = work
        }
    }

    public static func text(_ inputs: Inputs) -> String {
        var lines = header(inputs)
        for session in LaunchSession.allCases {
            let specs = CheckCatalog.all.filter { $0.session == session }
            lines.append("")
            lines
                .append("Session \(session.rawValue) (\(session.summary)): " + projects(session)
                    .joined(separator: ", "))
            for spec in specs {
                lines.append("  \(spec.id) \(spec.title) [\(spec.covers.joined(separator: ", "))]"
                    + (spec.movesPointer ? " (moves the real pointer, guarded)" : ""))
                lines.append("    steps: \(spec.steps)")
                lines.append("    pass:  \(spec.pass)")
                for need in spec.needs {
                    lines.append("    needs: \(need)")
                }
            }
            if session == .twoWindows {
                lines.append("  L1 (two windows): the switch timing of L1 repeated across the two windows")
            }
            if session == .noAITool {
                lines.append("  L8 (no AI tool): New AI Session with no `claude` in the login shell")
            }
        }
        lines += cleanup(inputs)
        return lines.joined(separator: "\n") + "\n"
    }

    static func header(_ inputs: Inputs) -> [String] {
        [
            "UX1 live check: dry run (nothing launched, copied or written)",
            "go file: \(inputs.goFile) (\(inputs.goFileExists ? "present" : "absent: a live run would refuse"))",
            "source app: \(inputs.app)",
            "copy: \(inputs.work)/\(BundleRename.copyExecutable).app, bundle id \(BundleRename.copyBundleID), "
                + "executable \(BundleRename.copyExecutable), ad hoc signed; addressed by PID only",
            "fixtures: \(inputs.work)/fixtures (under /private/tmp; R1: ~/Documents caused a privacy prompt)",
            "evidence: \(inputs.evidence)",
            "guards: frontmost = the copy (PID + bundle id) before every event; for clicks the window under the point "
                + "is the copy's; \(Limits.focusLossesEndingRun) focus losses end the run; window-only screenshots "
                + "(screencapture -l), a refusal is reported once as \"needs Screen Recording permission\"",
            "input: keys posted to the copy's PID; pointer moves and clicks through the HID tap (hover needs the real "
                + "pointer), each after the guard; the pointer goes back where it was at the end",
        ]
    }

    public static func projects(_ session: LaunchSession) -> [String] {
        switch session {
        case .oneWindow:
            [FixturePlan.projectA, FixturePlan.projectB, FixturePlan.large, FixturePlan.switching,
             FixturePlan.committing]
        case .twoWindows: [FixturePlan.windowOne, FixturePlan.windowTwo]
        case .noAITool: [FixturePlan.windowOne]
        }
    }

    static func cleanup(_ inputs: Inputs) -> [String] {
        [
            "",
            "after each session: quit the copy by its recorded PID (force quit by PID after \(Int(Timing.quitTimeout)) s), "
                + "defaults delete \(BundleRename.copyBundleID), remove its saved state and Application Support folder",
            "after the run: remove the copy and \(inputs.work); never touch \(BundleRename.userBundleID)",
            "exit status: 0 all pass, 1 a fail, 2 blocked or stopped, 3 only \"needs\" left",
        ]
    }
}
