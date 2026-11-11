import CoreKit
import Foundation
@testable import TerminalKit

/// Synthetic byte streams as Kite's zsh script writes them (brief 49 Peer 1), for both engines' stream tests.
enum ShellIntegrationStream {
    private static let escape = "\u{1B}]"
    private static let bell = "\u{07}"

    static func osc(_ body: String) -> String {
        escape + body + bell
    }

    /// `A` as the script sends it: OSC 133, then OSC 633.
    static var promptStart: String {
        osc("133;A") + osc("633;A")
    }

    /// One command typed at a prompt (`% ` + the text), its `E`/`C` marks, its output lines and its `D` marks; the
    /// OSC 633 `C` and `D` are signed with `nonce` as the script signs them (brief 49 fix round 2, N1).
    static func command(_ text: String, escaped: String? = nil, nonce: String, output: [String], exit: Int) -> String {
        var stream = "% " + text.replacingOccurrences(of: "\n", with: "\r\n") + "\r\n"
        stream += osc("633;E;" + (escaped ?? text) + ";" + nonce) + commandStart(nonce: nonce)
        stream += output.map { $0 + "\r\n" }.joined()
        return stream + commandFinished(exit, nonce: nonce)
    }

    /// `C` as the script sends it: OSC 133, then OSC 633 signed with `nonce`.
    static func commandStart(nonce: String) -> String {
        osc("133;C") + osc("633;C;" + nonce)
    }

    /// `D;<exit>` as the script sends it: OSC 133, then OSC 633 signed with `nonce`.
    static func commandFinished(_ exit: Int, nonce: String) -> String {
        osc("133;D;\(exit)") + osc("633;D;\(exit);" + nonce)
    }

    /// `C` and `D;<exit>` as a program's output or a remote shell would print them: unsigned, both OSC numbers.
    static func forgedCommandMarks(exit: Int) -> String {
        osc("133;C") + osc("633;C") + osc("133;D;\(exit)") + osc("633;D;\(exit)")
    }

    static func bytes(_ stream: String) -> [UInt8] {
        Array(stream.utf8)
    }

    /// A configuration with the integration set up and a shell named zsh (never started by these tests).
    @MainActor
    static func configuration(in directory: URL) throws -> TerminalConfiguration {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: directory.appending(path: "zsh", directoryHint: .notDirectory)
        )
        return TerminalConfiguration(
            workingDirectory: base.workingDirectory, shellEnvironment: base.shellEnvironment,
            fontName: base.fontName, fontSize: base.fontSize, environmentOverrides: base.environmentOverrides,
            shellIntegration: ShellIntegrationSetup(wrapperFolder: directory.appending(path: "wrapper"))
        )
    }
}
