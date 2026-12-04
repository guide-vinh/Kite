import CoreKit
import Foundation

/// The facts poll of the open Chats (CHATVIEW, Lead note a). The menu bar's facts are read only while the menu bar or
/// the sessions board wants them, so a Chat runs its own poll: every `WorkspaceChatServices.pollInterval` while at
/// least one Chat is open, each open tab's agent process is asked for again, its facts are read off the main actor
/// (`AgentSessionFactsReading`) and handed to its Chat (`ChatViewModel.refresh(facts:)`): the "Working · tool"
/// footer follows, and the Chat locates its transcript again, so `/clear` or `/resume` switches files. A tab whose
/// agent ended gets `nil` facts (its Chat then says there is no session). The poll stops when the last Chat closes.
extension TerminalChatViewModel {
    func startPolling() {
        guard pollTask == nil else {
            return
        }
        let interval = services.pollInterval
        let sleep = services.sleep
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await sleep(interval)
                } catch {
                    return // Cancelled: the last Chat closed or the workspace went away.
                }
                guard let self else {
                    return
                }
                await refreshOpenChats()
            }
        }
    }

    func stopPollingIfIdle() {
        guard chats.isEmpty else {
            return
        }
        pollTask?.cancel()
        pollTask = nil
    }

    /// One round: each open Chat gets its tab's current facts. Tests call it directly.
    func refreshOpenChats() async {
        for (id, chat) in chats {
            guard chats[id] === chat else {
                continue // Closed while an earlier Chat of this round was read: nothing more is read for it.
            }
            guard let tab = terminal.tabs.first(where: { $0.id == id }) else {
                close(id) // Its tab is gone (closed without the hook, e.g. all tabs at once).
                continue
            }
            let facts = await facts(of: tab)
            guard chats[id] === chat else {
                continue // Closed or reopened while the facts were read.
            }
            await chat.refresh(facts: facts)?.value
        }
    }

    private func facts(of tab: TerminalTab) async -> AgentSessionFacts? {
        guard let process = await agentProcess(tab), process.kind == .claude else {
            return nil
        }
        let folder = await workingFolder(tab) ?? terminal.projectRoot
        guard chats[tab.id] != nil else {
            return nil // Its Chat closed while the process was looked up: no read for a closed Chat.
        }
        return await services.facts.facts(for: process, workingDirectory: folder)
    }
}
