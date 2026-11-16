import AppKit
@testable import Kite
import Testing

/// Where `TerminalAgentKeyParityTests` puts an `AgentKeyTerminal`, its view first responder:
/// - `.window`: alone, as the content view of a plain window;
/// - `.findBarOpen`: the same, with the view's find bar opened and the keyboard given back to the terminal;
/// - `.tab`: as the terminal tab of the real project window (`ToolWindowsWindow`, fakes only; the fake session shows
///   the real view), the terminal tool window shown under the editor;
/// - `.maximized`: the same tab, maximized (View > Tool Windows > Maximize Terminal).
@MainActor
struct AgentKeyHost {
    let window: NSWindow
    private let project: ToolWindowsWindow?

    static func make(
        _ terminal: AgentKeyTerminal, place: TerminalAgentKeyParityTests.Place
    ) async throws -> AgentKeyHost {
        switch place {
        case .window, .findBarOpen:
            let window = plainWindow(hosting: terminal.view)
            if place == .findBarOpen {
                terminal.openFindBarKeepingTerminalFocus(in: window)
                #expect(terminal.showsFindBar, "\(terminal.engine): the find bar is open")
            }
            return AgentKeyHost(window: window, project: nil)
        case .tab, .maximized:
            let project = try await ToolWindowsWindow.make(
                sidebarVisible: true, terminalVisible: true, sessions: [FakeTerminalSession(view: terminal.view)]
            )
            #expect(await Poll.until { terminal.view.window === project.window }, "the terminal is in the window")
            if place == .maximized {
                project.workspace.toggleTerminalMaximized()
                #expect(project.workspace.toolWindows.isTerminalMaximized)
                #expect(await Poll.until { project.editorFrame() == nil }, "maximized: the editor is hidden")
            }
            #expect(project.window.makeFirstResponder(terminal.view))
            return AgentKeyHost(window: project.window, project: project)
        }
    }

    func close() async {
        if let project {
            await project.close()
        } else {
            window.close()
        }
    }

    private static let frame = NSRect(x: 0, y: 0, width: 480, height: 240)

    private static func plainWindow(hosting view: NSView) -> NSWindow {
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        view.frame = frame
        window.contentView = view
        #expect(window.makeFirstResponder(view))
        return window
    }
}
