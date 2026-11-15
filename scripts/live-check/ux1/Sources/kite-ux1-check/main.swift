import AppKit
import Foundation
import UX1CheckCore

// UX1 live-check tool (brief docs/slp/briefs/UX1-fixes.md, "P7 live-check tool"). Run through run.sh only:
//   --self-test  the pure parts' tests (no app, no input, no file written)
//   --dry-run    the plan, nothing launched, copied or written
//   --live       the run itself: refused unless build/live-check/UX1.go exists (this tool never creates it)

guard let arguments = ToolArguments.parse(Array(CommandLine.arguments.dropFirst())) else {
    FileHandle.standardError.write(Data((ToolArguments.usage + "\n").utf8))
    exit(64)
}

switch arguments {
case .selfTest:
    exit(SelfTest.run())
case let .dryRun(paths):
    let work = PathSafety.workFolder(timestamp: PathSafety.timestamp(Date()))
    print(RunPlan.text(RunPlan.Inputs(
        app: paths.app, goFile: paths.goFile, goFileExists: FileManager.default.fileExists(atPath: paths.goFile),
        evidence: paths.evidence, work: work
    )), terminator: "")
    exit(0)
case let .live(paths):
    _ = NSApplication.shared // AppKit set up for activation (L6, L9d); no window, no Dock icon
    NSApplication.shared.setActivationPolicy(.accessory)
    exit(LiveRun(paths: paths).start())
}
