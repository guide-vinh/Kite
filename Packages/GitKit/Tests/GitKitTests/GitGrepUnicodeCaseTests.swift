import CoreKit
import Foundation
@testable import GitKit
import os
import ProcessKit
import Testing

/// Case-insensitive Find in Files of non-ASCII literals in a repository, against real git under `LC_ALL=C`
/// (review 24, R4; Supervisor decision: rewrite the query, keep the C locale).
struct GitGrepUnicodeCaseTests {
    private static let vietnamese = [
        "Đường một", "ĐƯỜNG hai", "đường ba", "xđường bốn", "ăđường năm", "Đường. sáu", "đườngs bảy", "duong tám",
    ]
    private static let german = ["Über alles", "uber nicht", "STRASSE", "strasse", "Straße", "STRAẞE", "Strase"]
    private static let literal = ["a.b(ö)*", "a.b(Ö)*", "axb(ö)*", "a.b(ö)", "A.B(Ö)*x"]

    private func makeSearcher(_ sandbox: GitTestSandbox) -> GitGrepContentSearcher {
        GitGrepContentSearcher(
            runner: FoundationProcessRunner(logger: Logger(subsystem: GitTestSandbox.subsystem, category: "test")),
            locator: PathExecutableLocator(), environment: sandbox.environment,
            loggerFactory: LoggerFactory(subsystem: GitTestSandbox.subsystem)
        )
    }

    private func makeRepository(_ sandbox: GitTestSandbox) async throws -> URL {
        let repository = try await sandbox.makeRepository("unicode")
        try sandbox.write("vi.txt", Self.vietnamese.joined(separator: "\n") + "\n", in: repository)
        try sandbox.write("de.txt", Self.german.joined(separator: "\n") + "\n", in: repository)
        try sandbox.write("lit.txt", Self.literal.joined(separator: "\n") + "\n", in: repository)
        let decomposed = "Đường NFD\nĐƯỜNG NFD\n".decomposedStringWithCanonicalMapping
        try sandbox.write("nfd.txt", decomposed, in: repository)
        try sandbox.write("nfc.txt", "Ý kiến\n", in: repository)
        try await sandbox.commitAll("unicode", in: repository)
        return repository
    }

    private func search(
        _ query: ContentSearchQuery,
        _ sandbox: GitTestSandbox,
        _ repository: URL
    ) async throws -> [ContentSearchMatch] {
        try await makeSearcher(sandbox).search(query, in: repository, limit: 100).matches
    }

    /// The highlighted text of each match, by UTF-16 ranges (what the UI shows), as raw scalars.
    private func highlights(_ matches: [ContentSearchMatch]) -> [[Unicode.Scalar]] {
        matches.flatMap { match in
            match.matchRanges.map { range in
                let text = (match.lineText as NSString).substring(with: NSRange(
                    location: range.lowerBound,
                    length: range.count
                ))
                return Array(text.unicodeScalars)
            }
        }
    }

    private func lines(_ matches: [ContentSearchMatch], in path: String) -> [Int] {
        matches.filter { $0.relativePath == path }.map(\.line)
    }

    @Test func vietnameseFindsEveryCaseAndHighlightsIt() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let insensitive = try await search(ContentSearchQuery(pattern: "đường"), sandbox, repository)
        let sensitive = try await search(
            ContentSearchQuery(pattern: "đường", isCaseSensitive: true),
            sandbox,
            repository
        )

        #expect(lines(insensitive, in: "vi.txt") == [1, 2, 3, 4, 5, 6, 7])
        let viMatches = insensitive.filter { $0.relativePath == "vi.txt" }
        #expect(highlights(Array(viMatches.prefix(3))).map { String(String.UnicodeScalarView($0)) }
            == ["Đường", "ĐƯỜNG", "đường"])
        #expect(viMatches[3].matchRanges == [1 ..< 6])
        #expect(lines(sensitive, in: "vi.txt") == [3, 4, 5, 7])
    }

    /// An NFC query finds text stored in NFD, and an NFD query finds NFC text; the highlight covers the stored
    /// (decomposed) characters exactly.
    @Test func normalizationFormsMatchEachOther() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let nfcQuery = try await search(ContentSearchQuery(pattern: "đường"), sandbox, repository)
        let nfdQuery = try await search(
            ContentSearchQuery(pattern: "Ý KIẾN".decomposedStringWithCanonicalMapping), sandbox, repository
        )

        let nfd = nfcQuery.filter { $0.relativePath == "nfd.txt" }
        #expect(nfd.map(\.line) == [1, 2])
        let stored = ["Đường", "ĐƯỜNG"].map { Array($0.decomposedStringWithCanonicalMapping.unicodeScalars) }
        #expect(highlights(nfd) == stored)
        #expect(nfdQuery.map(\.relativePath) == ["nfc.txt"])
        #expect(highlights(nfdQuery) == [Array("Ý kiến".unicodeScalars)])
    }

    /// `ß` matches every spelling of "ss" (like the folder search's ICU folding), but not `ẞ` (documented).
    @Test func germanUmlautAndSharpS() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let umlaut = try await search(ContentSearchQuery(pattern: "über"), sandbox, repository)
        let sharp = try await search(ContentSearchQuery(pattern: "straße"), sandbox, repository)
        let sharpSensitive = try await search(
            ContentSearchQuery(pattern: "Straße", isCaseSensitive: true), sandbox, repository
        )

        #expect(lines(umlaut, in: "de.txt") == [1])
        #expect(lines(sharp, in: "de.txt") == [3, 4, 5])
        #expect(highlights(sharp).map { String(String.UnicodeScalarView($0)) } == ["STRASSE", "strasse", "Straße"])
        #expect(lines(sharpSensitive, in: "de.txt") == [5])
    }

    /// git's `-w` under `LC_ALL=C` accepts `ăđường` (ă is non-word bytes); the Unicode post-filter drops it.
    @Test func wholeWordUsesUnicodeWordBoundaries() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let word = try await search(ContentSearchQuery(pattern: "đường", isWholeWord: true), sandbox, repository)

        #expect(lines(word, in: "vi.txt") == [1, 2, 3, 6])
        #expect(lines(word, in: "nfd.txt") == [1, 2])
    }

    @Test func metacharactersOfTheLiteralMatchOnlyLiterally() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let found = try await search(ContentSearchQuery(pattern: "a.b(ö)*"), sandbox, repository)

        #expect(found.map(\.relativePath) == ["lit.txt", "lit.txt", "lit.txt"])
        #expect(found.map(\.line) == [1, 2, 5])
        #expect(found.last?.matchRanges == [0 ..< 7])
    }

    /// Why alternation groups: under `LC_ALL=C` (the searcher's environment) a bracket class is byte-wise, so the
    /// bracket spelling finds nothing while the alternation spelling finds every case.
    @Test func bracketClassesFailUnderTheCLocale() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)
        let bracket = ContentSearchQuery(pattern: "[đĐ][ưƯ][ờỜ][nN][gG]", isCaseSensitive: true, isRegex: true)
        let alternation = ContentSearchQuery(pattern: "(đ|Đ)(ư|Ư)(ờ|Ờ)[nN][gG]", isCaseSensitive: true, isRegex: true)

        #expect(try await search(bracket, sandbox, repository).isEmpty)
        #expect(try await lines(search(alternation, sandbox, repository), in: "vi.txt") == [1, 2, 3, 4, 5, 6, 7])
    }

    /// Regex mode is unchanged: `-i` folds ASCII only inside a repository (documented in FR-SEARCH-05 and the
    /// regex toggle's help).
    @Test func caseInsensitiveRegexStaysASCIIOnly() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await makeRepository(sandbox)

        let regex = try await search(ContentSearchQuery(pattern: "über", isRegex: true), sandbox, repository)

        #expect(regex.isEmpty)
    }
}
