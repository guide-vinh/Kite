import Foundation

extension CheckCatalog {
    /// audit0110: checks a QA Peer added for the 0.1.10 features with no live coverage.
    static let auditChecks: [CheckDefinition] = [
        CheckDefinition(id: "AU.trust", title: "Git trust sheet: ask, Cancel, Trust, changed hook", expected: """
        audit-trust (a repository with an executable pre-commit hook and README.md changed, not staged) open, Changes \
        shown. Stage and Unstage ask nothing (git add / reset never run pre-commit). With an executable \
        post-index-change hook added, Stage asks "This repository runs its own code on …" naming "Hook: \
        post-index-change" and not pre-commit; Cancel stages nothing and Stage asks again; Trust and Continue stages \
        the file; Unstage then asks nothing; after the hook's content changes, Stage asks again.
        """),
    ]
}
