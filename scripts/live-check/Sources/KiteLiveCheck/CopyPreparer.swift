import Foundation
import LiveCheckCore

/// `prepare`: copies the given Kite.app to the agent folder as `KiteAgentCheck.app`, renames its executable and
/// Info.plist, re-signs it ad hoc, verifies it, and checks that no running process conflicts with it.
@MainActor
struct CopyPreparer {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func prepare(source: URL) async throws {
        let identity = paths.identity
        let sourcePlist = source.appendingPathComponent("Contents/Info.plist")
        guard let sourceData = FileManager.default.contents(atPath: sourcePlist.path) else {
            throw HarnessError.sourceAppInvalid("no Info.plist at \(sourcePlist.path)")
        }
        let renamed = try InfoPlistRename(identity: identity).rename(sourceData)
        console.step("prepare: \(source.path) (\(renamed.sourceBundleID)) → \(paths.copyApp.path)")
        try await ProcessSnapshotReader(tools: tools).requireNoConflicts(paths: paths, expectedPID: nil)
        try removeOldCopy()
        try FileManager.default.createDirectory(at: paths.agentFolder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: source, to: paths.copyApp)
        try renameExecutable(from: renamed.sourceExecutable)
        try renamed.data.write(to: paths.copyInfoPlist, options: .atomic)
        let codesign = try tools.tool("codesign")
        _ = try await tools.shell.checked(codesign, ["-f", "-s", "-", paths.copyApp.path])
        let verify = try await tools.shell.checked(
            codesign,
            ["--verify", "--strict", "--verbose=2", paths.copyApp.path]
        )
        console.line("codesign --verify --strict: OK \(verify.combined)")
        try readBack(sourceExecutable: renamed.sourceExecutable)
        try await ProcessSnapshotReader(tools: tools).requireNoConflicts(paths: paths, expectedPID: nil)
        console.line("process conflicts: none")
    }

    /// An existing copy is replaced only when its Info.plist names the copy's bundle id.
    private func removeOldCopy() throws {
        let manager = FileManager.default
        guard manager.fileExists(atPath: paths.copyApp.path) else { return }
        guard PlistReader.bundleID(at: paths.copyInfoPlist) == paths.identity.bundleID,
              paths.isInsideAgentFolder(paths.copyApp)
        else { throw HarnessError.existingCopyNotOurs(paths.copyApp.path) }
        try CleanupPathPolicy(identity: paths.identity).validate(paths.copyApp.path)
        try manager.removeItem(at: paths.copyApp)
        console.line("removed the previous copy")
    }

    private func renameExecutable(from sourceName: String) throws {
        let macOS = paths.copyApp.appendingPathComponent("Contents/MacOS", isDirectory: true)
        let old = macOS.appendingPathComponent(sourceName)
        guard sourceName != paths.identity.executableName else { return }
        guard FileManager.default.fileExists(atPath: old.path) else {
            throw HarnessError.sourceAppInvalid("executable \(sourceName) missing in Contents/MacOS")
        }
        try FileManager.default.moveItem(at: old, to: paths.copyExecutable)
    }

    private func readBack(sourceExecutable: String) throws {
        guard let plist = PlistReader.dictionary(at: paths.copyInfoPlist) else {
            throw HarnessError.copyVerificationFailed("Info.plist of the copy is unreadable")
        }
        let identity = paths.identity
        let expected: [(String, String)] = [
            (InfoPlistRename.identifierKey, identity.bundleID),
            (InfoPlistRename.executableKey, identity.executableName),
            (InfoPlistRename.nameKey, identity.bundleName),
            (InfoPlistRename.displayNameKey, identity.displayName),
        ]
        for (key, value) in expected {
            let found = plist[key] as? String
            console.line("plist read-back: \(key) = \(found ?? "missing")")
            guard found == value else { throw HarnessError.copyVerificationFailed("\(key) is \(found ?? "missing")") }
        }
        let names = try FileManager.default
            .contentsOfDirectory(atPath: paths.copyExecutable.deletingLastPathComponent().path)
        console.line("Contents/MacOS: \(names.sorted().joined(separator: ", "))")
        guard names.contains(identity.executableName) else {
            throw HarnessError.copyVerificationFailed("\(identity.executableName) missing in Contents/MacOS")
        }
        guard sourceExecutable == identity.executableName || !names.contains(sourceExecutable) else {
            throw HarnessError.copyVerificationFailed("\(sourceExecutable) still present in Contents/MacOS")
        }
    }
}
