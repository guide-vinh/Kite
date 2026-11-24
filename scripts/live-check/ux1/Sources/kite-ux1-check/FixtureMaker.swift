import Foundation
import UX1CheckCore

/// Builds the fixture repositories and shell folders under `<work>/fixtures` (neutral names, no user config read).
struct FixtureMaker {
    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    let root: URL
    let home: String
    private let files = FileManager.default

    init(work: URL, home: String) {
        root = work.appendingPathComponent("fixtures")
        self.home = home
    }

    func path(_ name: String) -> URL {
        root.appendingPathComponent(name)
    }

    /// The ZDOTDIR of a session's login shell.
    func shellFolder(withAlias: Bool) -> URL {
        root.appendingPathComponent(withAlias ? "shell-alias" : "shell-plain")
    }

    func makeAll() throws(Failure) {
        for name in [FixturePlan.projectA, FixturePlan.projectB, FixturePlan.windowOne, FixturePlan.windowTwo] {
            try small(name)
        }
        try large()
        try switching()
        try committing()
        for alias in [true, false] {
            let folder = shellFolder(withAlias: alias)
            try write(
                FixturePlan.zshrc(withAlias: alias) + "export PATH=/usr/bin:/bin:/usr/sbin:/sbin\n",
                to: folder.appendingPathComponent(".zshrc")
            )
        }
    }

    private func small(_ name: String) throws(Failure) {
        let repo = path(name)
        try write(
            "# \(name)\n\nA sample project for the live check.\n",
            to: repo.appendingPathComponent(FixturePlan.editorFile)
        )
        for index in 0 ..< Limits.smallRepoTreeFiles {
            try write(
                "page \(index)\n",
                to: repo.appendingPathComponent(FixturePlan.treeFolder)
                    .appendingPathComponent(FixturePlan.treeFileName(index))
            )
        }
        for file in FixturePlan.changedFiles {
            try write("first\n", to: repo.appendingPathComponent(file))
        }
        try commitAll(repo, message: "first")
        for file in FixturePlan.changedFiles {
            try write("first\nsecond\n", to: repo.appendingPathComponent(file))
        }
    }

    private func large() throws(Failure) {
        let repo = path(FixturePlan.large)
        for index in 0 ..< Limits.largeRepoFiles {
            let folder = String(format: "part-%03d", index / Limits.largeRepoFilesPerFolder)
            try write(
                "item \(index)\n",
                to: repo.appendingPathComponent(folder).appendingPathComponent("item-\(index).txt")
            )
        }
        try commitAll(repo, message: "bulk")
        for index in 0 ..< Limits.largeRepoChanged {
            let folder = String(format: "part-%03d", index / Limits.largeRepoFilesPerFolder)
            try write(
                "item \(index)\nchanged\n",
                to: repo.appendingPathComponent(folder).appendingPathComponent("item-\(index).txt")
            )
        }
    }

    private func switching() throws(Failure) {
        let repo = path(FixturePlan.switching)
        try write("# switching\n", to: repo.appendingPathComponent(FixturePlan.editorFile))
        try write("base\n", to: repo.appendingPathComponent(FixturePlan.refusedFile))
        try commitAll(repo, message: "base")
        try git(repo, ["branch", FixturePlan.slowBranch])
        try git(repo, ["switch", "-q", "-c", FixturePlan.refusedBranch])
        try write("other\n", to: repo.appendingPathComponent(FixturePlan.refusedFile))
        try commitAll(repo, message: "other")
        try git(repo, ["switch", "-q", "main"])
        try hook(repo, "post-checkout", FixturePlan.postCheckoutHook)
    }

    private func committing() throws(Failure) {
        let repo = path(FixturePlan.committing)
        try write("# committing\n", to: repo.appendingPathComponent(FixturePlan.editorFile))
        try commitAll(repo, message: "base")
        try write("ready\n", to: repo.appendingPathComponent("ready-one.txt"))
        try git(repo, ["add", "ready-one.txt"])
    }

    func hook(_ repo: URL, _ name: String, _ body: String) throws(Failure) {
        let file = repo.appendingPathComponent(".git/hooks/\(name)")
        try write(body, to: file)
        do {
            try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        } catch {
            throw Failure(description: "chmod \(file.path): \(error.localizedDescription)")
        }
    }

    func write(_ text: String, to file: URL) throws(Failure) {
        do {
            try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: file, atomically: false, encoding: .utf8)
        } catch {
            throw Failure(description: "write \(file.path): \(error.localizedDescription)")
        }
    }

    func commitAll(_ repo: URL, message: String) throws(Failure) {
        if !files.fileExists(atPath: repo.appendingPathComponent(".git").path) {
            try git(repo, ["init", "-q", "-b", "main"])
        }
        try git(repo, ["add", "."]) // the fixture repository's own index, inside /private/tmp
        try git(repo, ["commit", "-q", "-m", message])
    }

    @discardableResult
    func git(_ repo: URL, _ arguments: [String]) throws(Failure) -> String {
        let result = Shell.git(repo.path, arguments, home: home)
        guard result.status == 0 else {
            throw Failure(
                description: "git \(arguments.joined(separator: " ")) in \(repo.lastPathComponent): \(result.output)"
            )
        }
        return result.output
    }
}
