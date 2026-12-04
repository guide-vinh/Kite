import Foundation
import LiveCheckCore

/// Writes the fixture shell every launch of the copy uses (`UpdateRelaunchFixture`, `CopyShellGuard`): the zsh
/// startup folder (only the stubs and the system folders on PATH), the Claude config folder and the `zsh` wrapper,
/// all under the stubs folder (removed with it). Written with the stubs on every fixture build; the update-relaunch
/// checks write it again (same files). Only the agent folder is written.
@MainActor
struct FixtureShellWriter {
    let paths: AgentPaths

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
            try Data(fixture.zshFileText(name).utf8).write(to: fixture.zshFolder.appending(path: name))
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
}
