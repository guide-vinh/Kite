import CoreKit
import Foundation
@testable import GitKit
import os
import ProcessKit
import Testing

/// Find in Files' globs as `git grep` pathspecs (brief 24, round D): git searches no file the globs reject where the
/// mapping is exact, and the result always equals the `GlobFilter` post-filter alone.
struct GitGrepGlobPathspecsTests {
    private static let trackedPaths = [
        "a.swift", "src/b.swift", "src/deep/c.swift", "build/d.txt", "build/x/e.swift", "src/build", "ab.txt",
        "a1.txt", "a[b]/g.txt", ":colon.txt",
    ]
    private static let untrackedPaths = ["src/deep2/u.swift", "newdir/x.txt", "newdir/build"]

    /// Globs whose pathspecs git matches exactly like `GlobFilter`.
    private static let exactGlobs: [GlobFilter] = [
        GlobFilter(includes: ["*.swift"], excludes: []),
        GlobFilter(includes: [], excludes: ["build"]),
        GlobFilter(includes: ["*.swift"], excludes: ["c.*"]),
        GlobFilter(includes: ["a[b1].txt", "?b.txt"], excludes: []),
        GlobFilter(includes: [], excludes: ["a[!b].txt"]),
        GlobFilter(includes: [":colon.txt"], excludes: []),
    ]

    /// Globs passed as a superset, or not passed (post-filter only).
    private static let otherGlobs: [GlobFilter] = [
        GlobFilter(includes: ["src/*.swift"], excludes: []),
        GlobFilter(includes: [], excludes: ["build/*"]),
        GlobFilter(includes: ["*.txt", "../x"], excludes: []),
        GlobFilter(includes: ["/abs/*.txt"], excludes: []),
        GlobFilter(includes: ["*.txt"], excludes: ["a\\1.txt", "[a-b]*"]),
    ]

    private func makeSearcher(_ sandbox: GitTestSandbox, maxOutputBytes: Int = GitKitLimits.grepMaxOutputBytes)
        -> GitGrepContentSearcher
    {
        GitGrepContentSearcher(
            runner: FoundationProcessRunner(logger: Logger(subsystem: GitTestSandbox.subsystem, category: "test")),
            locator: PathExecutableLocator(), environment: sandbox.environment,
            loggerFactory: LoggerFactory(subsystem: GitTestSandbox.subsystem), maxOutputBytes: maxOutputBytes
        )
    }

    private func makeRepository(_ sandbox: GitTestSandbox) async throws -> URL {
        let repository = try await sandbox.makeRepository("globs")
        for path in Self.trackedPaths {
            try sandbox.write(path, "needle \(path)\n", in: repository)
        }
        try await sandbox.commitAll("files", in: repository)
        for path in Self.untrackedPaths {
            try sandbox.write(path, "needle \(path)\n", in: repository)
        }
        return repository
    }

    private func query(_ globs: GlobFilter) -> ContentSearchQuery {
        ContentSearchQuery(pattern: "needle", includeGlobs: globs.includes, excludeGlobs: globs.excludes)
    }

    /// The files real git lists for the exact arguments the searcher passes.
    private func gitListed(_ globs: GlobFilter, sandbox: GitTestSandbox, in repository: URL) async throws
        -> Set<String>
    {
        var arguments = GitGrepContentSearcher.arguments(for: query(globs), maxCountPerFile: 100)
        arguments.insert("-l", at: 0)
        let result = try await sandbox.git(["grep"] + arguments, in: repository)
        return Set(String(decoding: result.standardOutput, as: UTF8.self).split(separator: "\0").map(String.init))
    }

    @Test func resultsEqualThePostFilterAlone() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        let searcher = makeSearcher(sandbox)
        let everything = query(GlobFilter(includes: [], excludes: []))
        let unfiltered = try await searcher.search(everything, in: repository, limit: 1000)
        #expect(unfiltered.matches.count == Self.trackedPaths.count + Self.untrackedPaths.count)

        for globs in Self.exactGlobs + Self.otherGlobs {
            let result = try await searcher.search(query(globs), in: repository, limit: 1000)
            let expected = unfiltered.matches.filter { globs.accepts($0.relativePath) }
            #expect(result == ContentSearchResult(matches: expected, isTruncated: false), "\(globs)")
        }
    }

    /// git itself (no post-filter) lists exactly the accepted files for the exact mappings, and a superset otherwise.
    @Test func gitItselfAppliesTheGlobs() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        let all = Set(Self.trackedPaths + Self.untrackedPaths)

        for globs in Self.exactGlobs {
            let listed = try await gitListed(globs, sandbox: sandbox, in: repository)
            #expect(listed == all.filter(globs.accepts), "\(globs)")
        }
        for globs in Self.otherGlobs {
            let listed = try await gitListed(globs, sandbox: sandbox, in: repository)
            #expect(listed.isSuperset(of: all.filter(globs.accepts)), "\(globs)")
        }
        let pathInclude = try await gitListed(Self.otherGlobs[0], sandbox: sandbox, in: repository)
        #expect(pathInclude == ["src/b.swift", "src/deep/c.swift", "src/deep2/u.swift"])
    }

    /// A file a name include rejects is never read by git: its lines would push the output over the tiny limit.
    @Test func aFileRejectedByANameIncludeIsNeverRead() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("bounded")
        let lines = (1 ... 5000).map { "needle line \($0)" }.joined(separator: "\n")
        try sandbox.write("a-big.log", lines + "\n", in: repository)
        try sandbox.write("small.txt", "needle\n", in: repository)
        let searcher = makeSearcher(sandbox, maxOutputBytes: 1024)

        let unfiltered = try await searcher.search(ContentSearchQuery(pattern: "needle"), in: repository, limit: 100)
        let included = try await searcher.search(
            ContentSearchQuery(pattern: "needle", includeGlobs: ["*.txt"]), in: repository, limit: 100
        )

        #expect(unfiltered.isTruncated)
        let small = ContentSearchMatch(
            relativePath: "small.txt", line: 1, column: 1, lineText: "needle", matchRanges: [0 ..< 6]
        )
        #expect(included == ContentSearchResult(matches: [small], isTruncated: false))
    }

    @Test func mappingOfEachKindOfGlob() {
        let globs = GlobFilter(includes: ["*.swift", "src/*.m", ":x"], excludes: ["build", "build/*", "a[!b]?"])
        let unpassableInclude = GlobFilter(includes: ["*.swift", "../x"], excludes: ["c\\d", "[a-z]", "é*", "[]"])

        #expect(GitGrepPathspecs.globs(globs) == [
            ":(glob)**/*.swift", ":()src/*.m", ":(glob)**/:x", ":(exclude,glob)**/build", ":(exclude,glob)**/a[!b]?",
        ])
        #expect(GitGrepPathspecs.globs(unpassableInclude).isEmpty)
        #expect(GitGrepPathspecs.globs(GlobFilter(includes: ["/a/*"], excludes: [])).isEmpty)
    }
}
