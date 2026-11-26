import Foundation
import LiveCheckCore

/// Brief LC2-p5 item 4: `caffeinate -dimsu -w <harness pid>` for the live run (display, idle, disk and system sleep
/// held off, user activity declared). Started at run start, stopped in cleanup (also after an abort or a signal); `-w`
/// ends it with the harness should the harness die first. Changes no system setting.
@MainActor
final class SleepPreventer {
    private let tools: ToolBox
    private let console: Console
    private var process: Process?

    init(tools: ToolBox, console: Console) {
        self.tools = tools
        self.console = console
    }

    func start() throws {
        guard process == nil else { return }
        let caffeinate = Process()
        caffeinate.executableURL = try tools.tool(SleepAssertion.tool)
        caffeinate.arguments = SleepAssertion.arguments(harnessPID: ProcessInfo.processInfo.processIdentifier)
        caffeinate.standardInput = FileHandle.nullDevice
        caffeinate.standardOutput = FileHandle.nullDevice
        caffeinate.standardError = FileHandle.nullDevice
        try caffeinate.run()
        process = caffeinate
        console.line("caffeinate \(SleepAssertion.flags) started (pid \(caffeinate.processIdentifier))")
    }

    func stop() {
        guard let caffeinate = process else { return }
        process = nil
        if caffeinate.isRunning {
            caffeinate.terminate()
        }
        console.line("caffeinate stopped (pid \(caffeinate.processIdentifier))")
    }
}
