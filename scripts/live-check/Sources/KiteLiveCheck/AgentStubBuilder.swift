import Foundation
import LiveCheckCore

/// Makes the AI tool stubs (brief LC2-p1 item 1) under `<agent folder>/stubs/` on every fixture build, and removes them
/// in the final cleanup. Per kind: a copy of the harness's `bash` (symlinks resolved) at `interp/<kind>/bash`, ad hoc
/// re-signed (a copied system binary is killed by the kernel otherwise), and the script `bin/<kind>`
/// (`AgentStubScript`) that runs on it, and the fixture shell every launch of the copy uses (`FixtureShellWriter`).
/// Then `AgentStubSelfTest` runs each stub once outside the copy. Only that folder is ever written or removed.
@MainActor
struct AgentStubBuilder {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    var layout: AgentStubLayout {
        AgentStubLayout(paths: paths)
    }

    func build() async throws {
        let layout = layout
        try remove()
        if let problem = layout.problem() {
            throw HarnessError.fixtureFailed(problem)
        }
        let manager = FileManager.default
        try manager.createDirectory(at: layout.bin, withIntermediateDirectories: true)
        try manager.createDirectory(at: layout.control, withIntermediateDirectories: true)
        let bash = try tools.tool("bash").resolvingSymlinksInPath()
        for kind in AgentStubKind.allCases {
            try await makeInterpreter(kind, from: bash)
            let script = layout.script(kind)
            let text = AgentStubScript.text(kind: kind, layout: layout, limitSeconds: Timing.stubLifetimeSeconds)
            try Data(text.utf8).write(to: script)
            try manager.setAttributes(
                [.posixPermissions: FixtureContents.executablePermissions],
                ofItemAtPath: script.path
            )
        }
        try FixtureShellWriter(paths: paths).write() // Every launch of the copy uses it (AUDIT3 run 7).
        console.step("agent stubs made in \(layout.root.path) (interpreter copied from \(bash.path))")
        try await AgentStubSelfTest(layout: layout, console: console).run()
    }

    /// Removes the stubs folder (fixture builds and the final cleanup); only inside the agent folder.
    func remove() throws {
        let root = layout.root
        guard paths.isInsideAgentFolder(root) else {
            throw HarnessError.safetyRefusal("stubs folder \(root.path) is outside the agent folder")
        }
        if FileManager.default.fileExists(atPath: root.path) {
            try FileManager.default.removeItem(at: root)
        }
    }

    private func makeInterpreter(_ kind: AgentStubKind, from bash: URL) async throws {
        let interpreter = layout.interpreter(kind)
        try FileManager.default.createDirectory(
            at: interpreter.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try FileManager.default.copyItem(at: bash, to: interpreter)
        _ = try await tools.shell.checked(tools.tool("codesign"), ["--force", "--sign", "-", interpreter.path])
    }
}
