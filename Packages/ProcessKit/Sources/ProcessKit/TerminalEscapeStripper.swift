/// Removes terminal escape sequences from one line of output, in one pass (`BuildOutputProblemParserTests`).
///
/// Dropped: CSI (`ESC [` … final byte, e.g. SGR colours), C1 CSI, OSC (`ESC ]` … BEL or `ESC \`, e.g. hyperlinks and
/// titles) and two- or three-byte `ESC` sequences (`ESC (B`, `ESC =`). Lines come split at every newline character,
/// carriage returns included, so none is left inside a line.
enum TerminalEscapeStripper {
    private static let escape: Unicode.Scalar = "\u{1B}"
    private static let c1ControlSequenceIntroducer: Unicode.Scalar = "\u{9B}"
    private static let bell: Unicode.Scalar = "\u{07}"
    private static let csiIntroducer: Unicode.Scalar = "["
    private static let oscIntroducer: Unicode.Scalar = "]"
    private static let stringTerminatorFinal: Unicode.Scalar = "\\"
    private static let csiFinalBytes: ClosedRange<Unicode.Scalar> = "\u{40}" ... "\u{7E}"
    private static let intermediateBytes: ClosedRange<Unicode.Scalar> = "\u{20}" ... "\u{2F}"

    /// The scanner's position inside an escape sequence.
    private enum State {
        case text, escape, controlSequence, operatingSystemCommand, operatingSystemCommandEscape
    }

    static func strip(_ line: Substring) -> String {
        guard line.unicodeScalars.contains(where: needsWork) else { return String(line) }
        var output = String.UnicodeScalarView()
        var state = State.text
        for scalar in line.unicodeScalars {
            state = step(state, scalar, into: &output)
        }
        return String(output)
    }

    private static func needsWork(_ scalar: Unicode.Scalar) -> Bool {
        scalar == escape || scalar == c1ControlSequenceIntroducer
    }

    private static func step(_ state: State, _ scalar: Unicode.Scalar, into output: inout String.UnicodeScalarView)
        -> State
    {
        switch state {
        case .text:
            if scalar == escape {
                return .escape
            }
            if scalar == c1ControlSequenceIntroducer {
                return .controlSequence
            }
            output.append(scalar)
            return .text
        case .escape:
            if scalar == csiIntroducer {
                return .controlSequence
            }
            if scalar == oscIntroducer {
                return .operatingSystemCommand
            }
            return intermediateBytes.contains(scalar) ? .escape : .text
        case .controlSequence:
            return csiFinalBytes.contains(scalar) ? .text : .controlSequence
        case .operatingSystemCommand:
            if scalar == bell {
                return .text
            }
            return scalar == escape ? .operatingSystemCommandEscape : .operatingSystemCommand
        case .operatingSystemCommandEscape:
            return scalar == stringTerminatorFinal ? .text : .operatingSystemCommand
        }
    }
}
