import CoreKit
import Foundation

/// The commit draft across a relaunch (STATEFIX, `AppSettings.commitDrafts`), per repository. The first status of the
/// repository brings the remembered draft back into an empty field; from then on every change is written. While an
/// amend is on, the draft from before it is written (the amended commit's message is not a draft), and an unedited
/// merge message is not written (git gives it again).
extension CommitViewModel {
    /// The repository's first status: the remembered draft comes back when the field is empty (once).
    func restoreDraft(in repository: URL) {
        guard draftRepository == nil else {
            return
        }
        draftRepository = repository
        guard draft.isEmpty, let drafts,
              let saved = CommitDraftRecord.message(for: repository, in: drafts.value(for: AppSettings.commitDrafts))
        else {
            return
        }
        draft = saved
    }

    /// Writes the draft for the repository (nothing before its first status).
    func persistDraft() {
        guard let drafts, let repository = draftRepository else {
            return
        }
        let record = CommitDraftRecord(
            repository: repository, message: String(rememberedDraft.prefix(Limits.maxRememberedCommitDraftLength))
        )
        drafts.set(
            CommitDraftRecord.storing(
                record, in: drafts.value(for: AppSettings.commitDrafts), limit: Limits.maxRememberedStateProjects
            ),
            for: AppSettings.commitDrafts
        )
    }

    /// What is remembered of the field: the draft from before an amend, nothing for an unedited merge message.
    private var rememberedDraft: String {
        if case let .on(_, previousDraft) = amend.phase {
            return previousDraft
        }
        return draft == prefilledMessage ? "" : draft
    }
}
