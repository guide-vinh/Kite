import Foundation
import LiveCheckCore

/// The precondition before every launch of the copy (AUDIT3 run 7, `CopyShellGuard`): starts the fixture shell the
/// copy will use, as the copy starts it (the wrapper, with the copy's launch environment), once interactive and once
/// not, and asks what `claude` and `codex` resolve to. Anything but the stubs refuses the launch (an abort: the run
/// stops). The probe runs only `command -v` and `printf`; no agent is started.
@MainActor
struct CopyShellProbe {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func require(environment: [String: String]) async throws {
        let fixture = FixtureShellWriter(paths: paths).fixture
        let wrapper = fixture.shellWrapper
        guard FileManager.default.isExecutableFile(atPath: wrapper.path) else {
            throw HarnessError.safetyRefusal("the copy's fixture shell \(wrapper.path) is missing; no launch")
        }
        for arguments in CopyShellGuard.probeInvocations {
            let result = try await tools.shell.run(
                wrapper, arguments, extraEnvironment: environment, currentDirectory: paths.agentFolder,
                timeout: Timing.shellProbeTimeout
            )
            let problems = CopyShellGuard.problems(output: result.output, layout: fixture.layout)
            guard problems.isEmpty else {
                throw HarnessError.safetyRefusal("copy shell (\(arguments[0])): " + problems.joined(separator: "; "))
            }
        }
        console.line("copy shell: claude and codex resolve to the stubs in \(fixture.layout.bin.path)")
    }
}
