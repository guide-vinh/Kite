import CoreKit
import Foundation

/// The Amend toggle (git spec §6): `CommitAmendFlow` decides, this runs. The card opens every time the toggle turns on;
/// only its confirmation prefills the field and lets `commit()` amend.
extension CommitViewModel {
    var amendAvailability: CommitAmendAvailability {
        CommitAmendAvailability(presentation: presentation)
    }

    var isAmending: Bool {
        amend.amended != nil
    }

    /// The toggle can be used: to turn it on when amending is allowed, and always to turn it off.
    var canToggleAmend: Bool {
        !isCommitting && (isAmending || amendAvailability.isAvailable)
    }

    /// The card, once the last commit is known.
    var amendCard: GitAmendCard? {
        guard let summary = amend.asking else { return nil }
        var ahead: Int?
        if case let .available(commits) = amendAvailability {
            ahead = commits
        }
        return GitAmendCard(
            title: GitCommitText.amendTitle(),
            message: GitCommitText.amendConfirm(shortOID: summary.shortOID, subject: summary.subject, ahead: ahead)
        )
    }

    func toggleAmend() {
        guard canToggleAmend else { return }
        if isAmending {
            apply(.turnOff)
        } else if amend.phase == .off, service != nil, makeRoomForCard?() != false {
            apply(.request)
        }
    }

    /// The card's Amend and ⌘↩.
    func confirmAmend() {
        guard amend.asking != nil else { return }
        restoreFocus?()
        apply(.confirm(draft: draft))
    }

    /// Cancel, esc, a click outside the card, another card opening: the toggle stays off and the draft as it was.
    func cancelAmend() {
        let wasShown = amend.asking != nil
        guard wasShown || amend.phase == .loading else { return }
        amendTask?.cancel()
        apply(.cancel)
        if wasShown {
            restoreFocus?()
        }
    }

    /// A status took away what the amend relied on (a push, a merge starting): it turns off.
    func reconcileAmend(with presentation: GitStatusPresentation) {
        guard !CommitAmendAvailability(presentation: presentation).isAvailable, !isCommitting else { return }
        if isAmending {
            apply(.turnOff)
        } else {
            cancelAmend()
        }
    }

    private func apply(_ event: CommitAmendFlow.Event) {
        switch amend.apply(event) {
        case .loadLastCommit:
            loadLastCommit()
        case let .setDraft(text):
            draft = text
        case nil:
            break
        }
    }

    private func loadLastCommit() {
        guard let service, let root = presentation?.repositoryRoot else {
            apply(.loaded(nil))
            return
        }
        amendTask = Task { [weak self] in
            do throws(GitError) {
                let summary = try await service.lastCommit(in: root)
                guard !Task.isCancelled else { return }
                self?.apply(.loaded(summary))
            } catch {
                guard !Task.isCancelled else { return }
                self?.log(.lastCommitFailed)
                self?.apply(.loaded(nil))
                self?.failure = CommitFailure(title: error.errorDescription ?? GitCommitText.rejectedTitle())
            }
        }
    }
}
