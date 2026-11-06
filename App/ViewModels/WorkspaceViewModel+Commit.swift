/// The commit area in the window.
extension WorkspaceViewModel {
    /// The amend card takes its turn among the window's cards, like the discard card (called once from `init`).
    func connectCommit() {
        commit.makeRoomForCard = { [weak self] in
            self?.makeRoomForDiscardCard() ?? false
        }
    }
}
