import CoreKit
import Foundation

/// Each terminal tab's Chat (CHATVIEW): a linked file opens in the editor at its line, a row's image shows in the
/// terminal's image viewer, ⌃⌘C brings a hidden tab's container on screen (`ContainerReveal`), and a closed tab closes
/// its Chat.
extension WorkspaceViewModel {
    func connectChat() {
        guard let chat else {
            return
        }
        chat.onOpenFile = { [weak self] link in
            self?.open(url: link.url, line: link.line ?? 1, column: 1)
        }
        chat.onOpenImage = { [weak imageViewer] image, name in
            imageViewer?.showImage(image, name: name)
        }
        chat.isHostShown = { [weak self] id in
            self?.isHostShown(ofTerminal: id) ?? true
        }
        chat.revealHost = { [weak self] id in
            guard let self, let host = host(ofTerminal: id) else { return }
            reveal(host)
        }
        terminal.onTabClosed = { [weak chat] id in
            chat?.tabClosed(id)
        }
    }
}
