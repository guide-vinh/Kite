import CoreKit
@testable import FileSystemKit
import Testing

struct MakefileTargetParserTests {
    private static let sample = """
    # Sample project (neutral fixture)
    .PHONY: build test lint
    .DEFAULT_GOAL := build
    CC = clang
    OUT := out/app
    FLAGS ::= -O2
    EXTRA ?= one:two
    MORE += three:four
    SHELL_OUT != echo five:six
    VERSION=1.0:beta
    export PATH_EXTRA := tools:bin
    include common.mk
    vpath %.c src:lib
    ifeq ($(MODE),fast:mode)
    endif

    build: deps ## Build the app
    \t$(CC) -o $(OUT) main.c
    \t@echo "done: ok"

    test: build \\
          lint ## Run the tests

    lint::
    \tswiftlint

    clean:: ## Remove output

    %.o: %.c
    \t$(CC) -c $<

    $(OUT): main.c
    \ttouch $@

    define RECIPE
    fake: target
    endef

    build: ## Duplicate later
    release/v1.2+x: # plain comment
    bản-dựng: ## Unicode name
    with\\ space: ## Escaped space
    .hidden:
    install uninstall: ## Two at once
    """

    private func names(_ text: String) -> [String] {
        MakefileTargetParser.tasks(in: text).tasks.map(\.name)
    }

    @Test func listsRuleTargetsInFileOrderAndSkipsEverythingElse() {
        let result = MakefileTargetParser.tasks(in: Self.sample)
        #expect(result.tasks.map(\.name) == [
            "build",
            "test",
            "lint",
            "clean",
            "release/v1.2+x",
            "install",
            "uninstall",
        ])
        #expect(result.skippedNames == 2)
    }

    @Test func descriptionsComeFromDoubleHashAndTheFirstOneWins() {
        let details = Dictionary(
            uniqueKeysWithValues: MakefileTargetParser.tasks(in: Self.sample).tasks.map { ($0.name, $0.detail) }
        )
        #expect(details["build"] == "Build the app")
        #expect(details["test"] == "Run the tests")
        #expect(details["lint"] == .some(nil))
        #expect(details["clean"] == "Remove output")
        #expect(details["release/v1.2+x"] == .some(nil))
        #expect(details["install"] == "Two at once")
        #expect(details["uninstall"] == "Two at once")
    }

    @Test func commandLinesAreReadyToTypeAtTheRoot() {
        let tasks = MakefileTargetParser.tasks(in: Self.sample).tasks
        #expect(tasks.first?.commandLine == "make build")
        #expect(tasks.first { $0.name == "release/v1.2+x" }?.commandLine == "make release/v1.2+x")
        #expect(tasks.allSatisfy { $0.kind == .make && $0.folder.isEmpty })
    }

    @Test func continuationJoinsPrerequisitesAndKeepsTheDescription() {
        let result = MakefileTargetParser.tasks(in: "all: one \\\n  two \\\n  three ## Everything\n")
        #expect(result.tasks.map(\.name) == ["all"])
        #expect(result.tasks.first?.detail == "Everything")
    }

    @Test func continuedAssignmentIsNoRule() {
        #expect(names("SOURCES = a.c \\\n  b.c:c.c\nreal:\n") == ["real"])
    }

    @Test func assignmentsThatLookLikeRulesAreSkipped() {
        let text = "A:=x\nB ::= y\nC :::= z\nD?=e:f\nE+=g:h\nF!=i:j\nG = k:l\nrule:\n"
        #expect(names(text) == ["rule"])
    }

    @Test func doubleColonRulesCountOnce() {
        #expect(names("clean::\n\trm a\nclean::\n\trm b\n") == ["clean"])
    }

    @Test func specialPatternAndComputedTargetsAreSkipped() {
        #expect(names(".PHONY: a\n.SUFFIXES:\n%.o: %.c\n$(BIN): x\n${OTHER}: y\nlib%.a:\nok:\n") == ["ok"])
    }

    @Test func defineBlocksAreSkippedIncludingNestedAndExportedOnes() {
        let text = "define A\nin_a:\ndefine B\nin_b:\nendef\nstill_a:\nendef\nexport define C\nin_c:\nendef\nafter:\n"
        #expect(names(text) == ["after"])
    }

    @Test func tabRecipeLineWithAColonIsSkipped() {
        #expect(names("run:\n\tnot_a_target: value\n\techo a:b\n") == ["run"])
    }

    @Test func duplicatesCollapseToTheFirstPlace() {
        #expect(names("b:\na:\nb:\nc:\na:\n") == ["b", "a", "c"])
    }

    @Test func laterDescriptionFillsAMissingOne() {
        let tasks = MakefileTargetParser.tasks(in: "a:\na: ## Later text\n").tasks
        #expect(tasks.map(\.detail) == ["Later text"])
    }

    @Test func unicodeAndEscapedSpaceNamesAreSkippedAndCounted() {
        let result = MakefileTargetParser.tasks(in: "dựng:\nmy\\ target:\n'quoted':\nok:\n")
        #expect(result.tasks.map(\.name) == ["ok"])
        #expect(result.skippedNames == 3)
    }

    @Test func crlfLinesSplitLikeLFLines() {
        #expect(names("one: ## First\r\n\techo one\r\ntwo:\r\n") == ["one", "two"])
        #expect(MakefileTargetParser.tasks(in: "one: ## First\r\n").tasks.first?.detail == "First")
    }

    @Test func emptyOrCommentOnlyTextHasNoTasks() {
        #expect(MakefileTargetParser.tasks(in: "").tasks.isEmpty)
        #expect(MakefileTargetParser.tasks(in: "# a: b\n## c: d\n").tasks.isEmpty)
    }

    @Test func fileNamesFollowMakesOrder() {
        #expect(MakefileTargetParser.fileNames == ["GNUmakefile", "makefile", "Makefile"])
    }
}
