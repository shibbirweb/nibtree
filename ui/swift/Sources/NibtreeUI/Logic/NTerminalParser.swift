/// A control sequence: `ESC [`, a private mark, numbers, more marks and a final letter.
struct NTerminalSequence: Equatable, Sendable {
    /// `?`, `>`, `=` or `<` before the numbers, or 0.
    var prefix: UInt8 = 0
    /// Each number with what follows it after colons. A missing one is 0.
    var params: [[Int]] = [[0]]
    var marks: [UInt8] = []
    var final: UInt8 = 0

    /// The number at `index`; a missing one and 0 both mean `fallback`.
    func number(_ index: Int, or fallback: Int = 1) -> Int {
        guard index < params.count, let value = params[index].first, value > 0 else {
            return fallback
        }
        return value
    }
}

/// Cuts a program's output into characters and commands, byte by byte: a character or a command may be split over two
/// writes.
struct NTerminalParser: Sendable {
    enum Action: Equatable {
        case print(UInt32)
        case control(UInt8)
        case escape(marks: [UInt8], final: UInt8)
        case sequence(NTerminalSequence)
        /// An operating system command, such as a title: its bytes.
        case system([UInt8])
    }

    private enum State {
        case ground, escape, sequence, system, skipped
    }

    private static let most = 65_536
    private static let mostParams = 32
    private static let highest = 99_999

    private var state = State.ground
    private var marks: [UInt8] = []
    private var sequence = NTerminalSequence()
    private var command: [UInt8] = []
    /// The bytes a character still misses, its bits so far, and the least code point that needs that many bytes.
    private var missing = 0
    private var bits: UInt32 = 0
    private var least: UInt32 = 0

    mutating func next(_ byte: UInt8) -> Action? {
        switch state {
        case .ground:
            return byte < 0x20 || byte == 0x7F ? control(byte) : decode(byte)
        case .escape:
            return byte < 0x20 ? control(byte) : readEscape(byte)
        case .sequence:
            return byte < 0x20 ? control(byte) : readSequence(byte)
        case .system, .skipped:
            return readString(byte)
        }
    }

    private mutating func control(_ byte: UInt8) -> Action? {
        missing = 0
        switch byte {
        case 0x1B:
            state = .escape
            marks = []
            return nil
        case 0x18, 0x1A:
            state = .ground
            return nil
        case 0x7F:
            return nil
        default:
            return .control(byte)
        }
    }

    /// UTF-8. Broken characters are dropped, as in xterm.
    private mutating func decode(_ byte: UInt8) -> Action? {
        if missing > 0, byte & 0xC0 == 0x80 {
            bits = bits << 6 | UInt32(byte & 0x3F)
            missing -= 1
            // The controls from 0x80 are no characters.
            return missing == 0 && bits >= max(least, 0xA0) && Unicode.Scalar(bits) != nil ? .print(bits) : nil
        }
        missing = 0
        switch byte {
        case ..<0x80:
            return .print(UInt32(byte))
        case 0xC2...0xDF:
            (missing, bits, least) = (1, UInt32(byte & 0x1F), 0x80)
        case 0xE0...0xEF:
            (missing, bits, least) = (2, UInt32(byte & 0x0F), 0x800)
        case 0xF0...0xF4:
            (missing, bits, least) = (3, UInt32(byte & 0x07), 0x1_0000)
        default:
            break
        }
        return nil
    }

    private mutating func readEscape(_ byte: UInt8) -> Action? {
        switch byte {
        case 0x20...0x2F:
            marks.append(byte)
            return nil
        case UInt8(ascii: "[") where marks.isEmpty:
            state = .sequence
            sequence = NTerminalSequence()
            return nil
        case UInt8(ascii: "]") where marks.isEmpty:
            state = .system
            command = []
            return nil
        // Device control and the other strings: read to their end and left out.
        case UInt8(ascii: "P") where marks.isEmpty, UInt8(ascii: "X") where marks.isEmpty,
            UInt8(ascii: "^") where marks.isEmpty, UInt8(ascii: "_") where marks.isEmpty:
            state = .skipped
            return nil
        default:
            state = .ground
            return byte < 0x7F ? .escape(marks: marks, final: byte) : nil
        }
    }

    private mutating func readSequence(_ byte: UInt8) -> Action? {
        switch byte {
        case UInt8(ascii: "0")...UInt8(ascii: "9"):
            let group = sequence.params.count - 1
            let last = sequence.params[group].count - 1
            let value = sequence.params[group][last] * 10 + Int(byte - UInt8(ascii: "0"))
            sequence.params[group][last] = min(value, Self.highest)
        case UInt8(ascii: ";"):
            if sequence.params.count < Self.mostParams {
                sequence.params.append([0])
            }
        case UInt8(ascii: ":"):
            if sequence.params[sequence.params.count - 1].count < Self.mostParams {
                sequence.params[sequence.params.count - 1].append(0)
            }
        case 0x3C...0x3F:
            sequence.prefix = byte
        case 0x20...0x2F:
            sequence.marks.append(byte)
        case 0x40...0x7E:
            state = .ground
            sequence.final = byte
            return .sequence(sequence)
        default:
            break
        }
        return nil
    }

    /// A string ends at a bell or at the escape of `ESC \`, whose backslash then means nothing.
    private mutating func readString(_ byte: UInt8) -> Action? {
        guard byte == 0x07 || byte == 0x1B || byte == 0x18 || byte == 0x1A else {
            if state == .system, command.count < Self.most {
                command.append(byte)
            }
            return nil
        }
        let isDone = state == .system && (byte == 0x07 || byte == 0x1B)
        state = byte == 0x1B ? .escape : .ground
        marks = []
        return isDone ? .system(command) : nil
    }
}
