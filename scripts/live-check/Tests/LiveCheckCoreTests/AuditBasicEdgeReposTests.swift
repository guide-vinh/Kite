import LiveCheckCore
import Testing

/// AB.git's edge repositories record facts from the window's texts (BG0112: they recorded none, so AB.git ended
/// "nothing was checked" although stage, discard and commit passed). Texts from BG0112's AX readouts.
struct AuditBasicEdgeReposTests {
    @Test func readoutsOfTheAppMeetTheExpectations() {
        #expect(AuditBasicEdgeRepo.noCommit.missing(in: ["main — No commits yet", "Opens branches"]).isEmpty)
        #expect(AuditBasicEdgeRepo.detached.missing(in: ["Detached at 8476796"]).isEmpty)
        #expect(AuditBasicEdgeRepo.merge.missing(in: [
            "Branch main, Merging", "Resolve 1 conflict first.", "f.txt, Conflicted",
        ]).isEmpty)
        #expect(AuditBasicEdgeRepo.plain.missing(in: ["Not a git repository", "Open in Terminal"]).isEmpty)
    }

    @Test func aMissingTextIsReported() {
        #expect(AuditBasicEdgeRepo.merge.missing(in: ["Branch main", "f.txt, Modified"])
            == ["Merging", "Resolve 1 conflict first.", "f.txt, Conflicted"])
        #expect(AuditBasicEdgeRepo.noCommit.missing(in: []) == ["No commits yet"])
    }

    @Test func onlyThePlainFolderHasNoCommitField() {
        #expect(AuditBasicEdgeRepo.all.map(\.name) == ["ab-nocommit", "ab-detached", "ab-merge", "ab-plain"])
        #expect(AuditBasicEdgeRepo.all.filter { !$0.isRepository } == [.plain])
    }
}
