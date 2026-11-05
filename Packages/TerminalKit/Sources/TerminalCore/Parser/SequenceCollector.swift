import Foundation

/// Collects the private marker, parameters and intermediates of an escape, CSI or DCS sequence, enforcing the
/// limits of `TerminalLimits` (TE-PAR-06, TE-PAR-07). Once a limit is exceeded it stops storing and the sequence
/// is dropped at its final byte.
struct SequenceCollector: Sendable, Equatable {
    private(set) var privateMarker: UInt8?
    private(set) var parameters: [CSIParameter] = []
    private(set) var intermediates: [UInt8] = []
    /// True when the sequence exceeded a limit and must be dropped.
    private(set) var isOverLimit = false
    /// Numbers stored so far (parameters plus sub-parameters).
    private(set) var numberCount = 0
    /// The number being read, `nil` while it is still empty.
    private var currentValue: Int?
    /// True when the number being read follows `:`.
    private var currentIsSubParameter = false
    /// True once any digit or separator was seen, so the last number must be stored at dispatch.
    private var hasParameterBytes = false

    /// Bytes or numbers currently held, for the fuzz bound.
    var heldCount: Int {
        (privateMarker == nil ? 0 : 1) + numberCount + intermediates.count
    }

    /// Back to the empty collector; the parameter and intermediate storage is kept (it is bounded by
    /// `TerminalLimits.maxParameters` and `maxIntermediates`), so a sequence allocates nothing once one was seen.
    mutating func clear() {
        privateMarker = nil
        parameters.removeAll(keepingCapacity: true)
        intermediates.removeAll(keepingCapacity: true)
        isOverLimit = false
        numberCount = 0
        currentValue = nil
        currentIsSubParameter = false
        hasParameterBytes = false
    }

    mutating func setPrivateMarker(_ byte: UInt8) {
        privateMarker = byte
    }

    mutating func collectIntermediate(_ byte: UInt8) {
        guard intermediates.count < TerminalLimits.maxIntermediates else {
            isOverLimit = true
            return
        }
        intermediates.append(byte)
    }

    /// Adds a digit, `:` or `;` to the parameters.
    mutating func collectParameter(_ byte: UInt8) {
        hasParameterBytes = true
        switch byte {
        case ParserByte.parameterSeparator:
            finishNumber()
            currentIsSubParameter = false
        case ParserByte.subParameterSeparator:
            finishNumber()
            currentIsSubParameter = true
        default:
            let digit = Int(byte - ParserByte.digitZero)
            // currentValue never exceeds maxParameterValue, so this cannot overflow.
            let value = (currentValue ?? 0) * ParserByte.decimalBase + digit
            currentValue = min(value, TerminalLimits.maxParameterValue)
        }
    }

    /// Stores the last number; call once at the final byte.
    mutating func finishParameters() {
        if hasParameterBytes {
            finishNumber()
            hasParameterBytes = false
        }
    }

    private mutating func finishNumber() {
        let value = currentValue
        currentValue = nil
        guard numberCount < TerminalLimits.maxParameters else {
            isOverLimit = true
            return
        }
        numberCount += 1
        if currentIsSubParameter, !parameters.isEmpty {
            parameters[parameters.count - 1].subParameters.append(value)
        } else {
            parameters.append(CSIParameter(value: value))
        }
    }
}
