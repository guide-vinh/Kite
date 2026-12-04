import Foundation
import LiveCheckCore

/// Writes the fixture shell every launch of the copy uses (`UpdateRelaunchFixture`, `CopyShellGuard`): the zsh
/// startup folder (only the stubs and the system folders on PATH), the Claude config folder and the `zsh` wrapper,
/// all under the stubs folder (removed with it). Written with the stubs on every fixture build; the update-relaunch
/// checks write it again (same files). Only the agent folder is written.
@MainActor
struct FixtureShellWriter {
    let paths: AgentPaths
    /// The harness's variable for a prompt of the fixture shell's own (hosted-pointer.sh: the runner's ~70 character
    /// host name in zsh's default prompt wraps typed commands at a 1024 pt window's width). Unset: zsh's default.
    static let promptVariable = "KITE_LIVE_CHECK_COPY_PROMPT"

    var fixture: UpdateRelaunchFixture {
        UpdateRelaunchFixture(layout: AgentStubLayout(paths: paths))
    }

    func write() throws {
        let manager = FileManager.default
        let fixture = fixture
        for folder in [fixture.zshFolder, fixture.sessionsFolder, fixture.shellWrapper.deletingLastPathComponent()] {
            guard paths.isInsideAgentFolder(folder) else {
                throw HarnessError.safetyRefusal("\(folder.path) is outside the agent folder")
            }
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        for name in UpdateRelaunchFixture.zshFiles {
            try Data(zshFileText(name, fixture).utf8).write(to: fixture.zshFolder.appending(path: name))
        }
        // The system's zsh (a zsh found first on the harness's PATH may be another build, even another CPU's).
        guard let zsh = UpdateRelaunchFixture.systemPath.map({ "\($0)/zsh" })
            .first(where: manager.isExecutableFile(atPath:))
        else { throw HarnessError.toolMissing("zsh in the system folders") }
        try Data(fixture.shellWrapperText(zsh: zsh).utf8).write(to: fixture.shellWrapper)
        try manager.setAttributes(
            [.posixPermissions: FixtureContents.executablePermissions], ofItemAtPath: fixture.shellWrapper.path
        )
    }

    /// The fixture's file, plus `PROMPT` in `.zshrc` when the harness names one (single quotes refused).
    private func zshFileText(_ name: String, _ fixture: UpdateRelaunchFixture) -> String {
        let text = fixture.zshFileText(name)
        guard name == ".zshrc", let prompt = ProcessInfo.processInfo.environment[Self.promptVariable],
              !prompt.isEmpty, !prompt.contains("'")
        else { return text }
        return text + "PROMPT='\(prompt)'\n"
    }
}
