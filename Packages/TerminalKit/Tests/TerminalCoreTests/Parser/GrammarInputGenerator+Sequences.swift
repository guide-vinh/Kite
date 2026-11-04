import TerminalCore

extension GrammarInputGenerator {
    /// `ESC`, 0–6 intermediates, then a final byte (sometimes any byte, to hit the invalid paths).
    mutating func escSequence() -> [UInt8] {
        var bytes = FixtureBytes.esc
        for _ in 0 ..< int(0 ... Constants.maxHeaderIntermediates) {
            bytes.append(byte(in: 0x20 ... 0x2F))
        }
        bytes.append(chance(90) ? byte(in: 0x30 ... 0x7E) : byte(in: 0x00 ... 0xFF))
        return bytes
    }

    /// A CSI body or DCS header: optional marker (sometimes misplaced), parameters with sub-parameters and empty
    /// values, intermediates, and a final byte (sometimes a stray byte instead).
    mutating func header(finalRange: ClosedRange<UInt8>) -> [UInt8] {
        var bytes: [UInt8] = []
        if chance(20) {
            bytes.append(byte(in: 0x3C ... 0x3F))
        }
        let count = int(0 ... Constants.maxHeaderParameters)
        for index in 0 ..< count {
            bytes += parameterNumber()
            if chance(5) {
                bytes.append(byte(in: 0x3C ... 0x3F))
            }
            if index < count - 1 {
                bytes.append(chance(70) ? UInt8(ascii: ";") : UInt8(ascii: ":"))
            }
        }
        for _ in 0 ..< (chance(70) ? 0 : int(1 ... Constants.maxHeaderIntermediates)) {
            bytes.append(byte(in: 0x20 ... 0x2F))
        }
        bytes.append(chance(95) ? byte(in: finalRange) : byte(in: 0x00 ... 0xFF))
        return bytes
    }

    /// Empty, small, near the clamp, or a very long digit string.
    private mutating func parameterNumber() -> [UInt8] {
        switch int(0 ... 4) {
        case 0: []
        case 1: Array(String(int(0 ... 255)).utf8)
        case 2: Array(String(int(TerminalLimits.maxParameterValue - 2 ... TerminalLimits.maxParameterValue + 2)).utf8)
        case 3: Array(String(random.next()).utf8)
        default: (0 ..< int(1 ... Constants.maxTextLength)).map { _ in byte(in: 0x30 ... 0x39) }
        }
    }

    mutating func osc() -> [UInt8] {
        var bytes = FixtureBytes.osc + stringBody(limit: TerminalLimits.maxOSCPayloadBytes)
        bytes += chance(30) ? FixtureBytes.bel : terminator()
        return bytes
    }

    /// String contents: short, or within `limitMargin` of the OSC/DCS limit on either side. Mostly printable and
    /// high bytes, with some C0 and DEL; ESC, CAN and SUB become spaces so the body itself never ends the string.
    /// A plain loop with hoisted bytes (same random draws, in the same order, as before) keeps debug builds fast.
    mutating func stringBody(limit: Int) -> [UInt8] {
        let length = chance(25)
            ? int(limit - Constants.limitMargin ... limit + Constants.limitMargin)
            : int(0 ... Constants.shortStringLength)
        let esc = FixtureBytes.esc[0]
        let can = FixtureBytes.can[0]
        let sub = FixtureBytes.sub[0]
        let space = UInt8(ascii: " ")
        var bytes: [UInt8] = []
        bytes.reserveCapacity(length)
        for _ in 0 ..< length {
            let value = chance(97) ? byte(in: 0x20 ... 0xFF) : byte(in: 0x00 ... 0x1F)
            bytes.append(value == esc || value == can || value == sub ? space : value)
        }
        return bytes
    }

    /// ST most of the time; otherwise ESC + another byte, CAN, SUB, or nothing (the string stays open).
    mutating func terminator() -> [UInt8] {
        switch int(0 ... 9) {
        case 0: FixtureBytes.esc + [byte(in: 0x20 ... 0x7E)]
        case 1: FixtureBytes.can
        case 2: FixtureBytes.sub
        case 3: []
        default: FixtureBytes.st
        }
    }
}
