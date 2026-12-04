import Foundation

/// What the claude stub printed for its input while its `paste` cue is on (CHATSEND), read from the terminal's text:
/// the marks of a bracketed paste's start and end, its line breaks, a Return, and the text it echoed between them.
/// Pure (`ChatSendTests`).
public enum StubPasteEcho {
    public enum Event: Sendable, Equatable {
        case pasteStart
        case pasteEnd
        case lineBreak
        case returnKey
        case text(String)
    }

    /// The events from the last paste start on (nothing when no paste started); blank lines are skipped.
    public static func events(in terminalText: String) -> [Event] {
        let lines = terminalText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard let start = lines.lastIndex(of: AgentStubScript.pasteStartMark) else {
            return []
        }
        return lines[start...].compactMap(event)
    }

    /// What a message sent from the Chat must look like: one paste holding its lines, then one Return.
    public static func expected(lines: [String]) -> [Event] {
        var events: [Event] = [.pasteStart]
        for (index, line) in lines.enumerated() {
            if index > 0 {
                events.append(.lineBreak)
            }
            events.append(.text(line))
        }
        return events + [.pasteEnd, .returnKey]
    }

    /// The text of the last paste (its text events joined; a line break inside it is `\n`, a wrap of the terminal's
    /// lines adds nothing) when that paste ended and one Return followed; `nil` otherwise (CHATIMAGE).
    public static func submittedPaste(in terminalText: String) -> String? {
        let events = events(in: terminalText)
        guard events.suffix(2) == [.pasteEnd, .returnKey] else {
            return nil
        }
        return events.dropFirst().dropLast(2).map { event in
            switch event {
            case let .text(text): text
            case .lineBreak: "\n"
            case .pasteStart, .pasteEnd, .returnKey: ""
            }
        }.joined()
    }

    private static func event(_ line: String) -> Event? {
        switch line {
        case "": nil
        case AgentStubScript.pasteStartMark: .pasteStart
        case AgentStubScript.pasteEndMark: .pasteEnd
        case AgentStubScript.pasteLineBreakMark: .lineBreak
        case AgentStubScript.returnMark: .returnKey
        default: .text(line)
        }
    }
}
