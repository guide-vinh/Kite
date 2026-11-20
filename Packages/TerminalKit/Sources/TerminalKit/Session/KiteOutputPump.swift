import CoreKit
import os
import TerminalCore

/// Carries PTY output into the engine and the engine's replies back to the PTY (T10, ADR 0031 D2/D6).
///
/// `deliver` runs on the PTY reader thread for each chunk: it copies the chunk (the buffer is valid only during the
/// call), feeds the engine, then sends what the emulator answered (DA, DSR, DECRQM, OSC colour reports …) to the PTY
/// writer. Neither step can block for long: the engine lock is held only to parse, and the writer never blocks
/// (`PTYWriter`). Replies produced before the writer is attached (output that arrives while `PseudoTerminal.start`
/// returns) wait here and are sent, in order, when it is. They wait in a `TerminalReplyBuffer` of
/// `TerminalLimits.maxPendingReplyBytes` (brief T18 fix round 1, SEC-04): the replies of one chunk that do not fit
/// are dropped whole (each reply stays whole) and counted, as the emulator does with its own buffer.
///
/// Holds the writer, never the `PseudoTerminal`: the terminal's reader holds this pump, so holding the terminal
/// would keep it alive after its owner is gone. Output that arrives after the session ended is still shown; replies
/// to it are dropped by the closed writer.
final class KiteOutputPump: Sendable {
    let engine: TerminalEngine
    private let logger: Logger
    private let target = OSAllocatedUnfairLock(initialState: ReplyTarget())

    private struct ReplyTarget: Sendable {
        var writer: PTYWriter?
        var waiting = TerminalReplyBuffer(capacity: TerminalLimits.maxPendingReplyBytes)
    }

    init(engine: TerminalEngine, logger: Logger) {
        self.engine = engine
        self.logger = logger
    }

    /// One chunk of PTY output. Called on the reader thread.
    func deliver(_ chunk: UnsafeRawBufferPointer) {
        engine.feed(Array(chunk))
        sendReplies()
    }

    /// From now on replies go to `writer`; the replies that waited are sent first.
    func attach(_ writer: PTYWriter) {
        target.withLock { target in
            target.writer = writer
            send(target.waiting.take(), to: writer)
        }
    }

    /// The replies waiting for a writer, and how many takes of replies were dropped because they did not fit (tests).
    var waitingReplies: TerminalReplyBuffer {
        target.withLock { $0.waiting }
    }

    /// Takes the engine's replies and sends them, or keeps them until a writer is attached. Called after each chunk
    /// and by the session after a theme change (a DEC mode 2031 colour-scheme report, KX-04). Takes and sends under
    /// the lock so replies keep their order across `attach` and between the reader and the main thread; the engine
    /// lock is only ever taken inside this one, and `PTYWriter.send` never blocks and never calls back.
    func sendReplies() {
        target.withLock { target in
            let replies = engine.takeReplies()
            guard !replies.isEmpty else {
                return
            }
            if let writer = target.writer {
                send(replies, to: writer)
            } else {
                target.waiting.append(replies)
            }
        }
    }

    private func send(_ replies: [UInt8], to writer: PTYWriter) {
        guard !replies.isEmpty else {
            return
        }
        do {
            try writer.send(replies)
        } catch {
            logger.error("Terminal replies were not sent: the program is not reading its input")
        }
    }
}
