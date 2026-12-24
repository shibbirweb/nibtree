/// A color a program asked for, in four bytes: the theme's own, one of the 256, or any other.
struct NTerminalColor: Hashable, Sendable {
    enum Kind: Equatable {
        case standard
        case indexed(Int)
        case rgb(red: Int, green: Int, blue: Int)
    }

    private let raw: UInt32

    static let standard = NTerminalColor(raw: 0)

    static func indexed(_ index: Int) -> NTerminalColor {
        NTerminalColor(raw: 1 << 24 | byte(index))
    }

    static func rgb(red: Int, green: Int, blue: Int) -> NTerminalColor {
        NTerminalColor(raw: 2 << 24 | byte(red) << 16 | byte(green) << 8 | byte(blue))
    }

    private static func byte(_ value: Int) -> UInt32 { UInt32(min(max(value, 0), 255)) }

    var kind: Kind {
        switch raw >> 24 {
        case 1: .indexed(Int(raw & 0xFF))
        case 2: .rgb(red: Int(raw >> 16 & 0xFF), green: Int(raw >> 8 & 0xFF), blue: Int(raw & 0xFF))
        default: .standard
        }
    }
}

/// How a cell looks.
struct NTerminalStyle: Hashable, Sendable {
    struct Marks: OptionSet, Hashable, Sendable {
        let rawValue: UInt8

        static let bold = Marks(rawValue: 1)
        static let dim = Marks(rawValue: 2)
        static let italic = Marks(rawValue: 4)
        static let inverse = Marks(rawValue: 8)
        static let invisible = Marks(rawValue: 16)
        static let strike = Marks(rawValue: 32)
        static let overline = Marks(rawValue: 64)
    }

    enum Underline: UInt8, Sendable {
        case none, single, double, curly, dotted, dashed
    }

    var ink = NTerminalColor.standard
    var paper = NTerminalColor.standard
    /// The underline's own color; standard is the ink's.
    var lineInk = NTerminalColor.standard
    var marks: Marks = []
    var underline = Underline.none
}

/// One cell of the grid.
struct NTerminalCell: Equatable, Sendable {
    var style = NTerminalStyle()
    /// 2 for a wide character, 0 for the cell under its right half.
    var width: UInt8 = 1
    /// The character's code point, 0 when nothing was written, or a code of `NTerminalClusters`.
    var code: UInt32 = 0

    static func blank(_ paper: NTerminalColor = .standard) -> NTerminalCell {
        var cell = NTerminalCell()
        cell.style.paper = paper
        return cell
    }
}

/// One row of the grid, always as many cells as the terminal has columns.
struct NTerminalLine: Equatable, Sendable {
    var cells: [NTerminalCell]
    /// It goes on from the line above, which was full.
    var continues = false

    init(cells: [NTerminalCell]) {
        self.cells = cells
    }

    init(columns: Int, paper: NTerminalColor = .standard) {
        cells = Array(repeating: .blank(paper), count: columns)
    }

    /// The columns up to the last written one.
    var length: Int {
        guard let last = cells.lastIndex(where: { $0.code != 0 }) else {
            return 0
        }
        return min(cells.count, last + Int(cells[last].width))
    }

    /// The columns up to the last one with something to draw.
    var drawnLength: Int {
        max(length, (cells.lastIndex { $0.style.paper != .standard } ?? -1) + 1)
    }

    func resized(to columns: Int) -> NTerminalLine {
        var line = self
        if columns < cells.count {
            line.cells.removeLast(cells.count - columns)
            // A wide character's right half was cut off.
            if let last = line.cells.last, last.width == 2 {
                line.cells[columns - 1] = .blank(last.style.paper)
            }
        } else {
            line.cells.append(contentsOf: repeatElement(NTerminalCell.blank(), count: columns - cells.count))
        }
        return line
    }
}

/// Characters of more than one code point, such as a letter with its accents, each kept once.
struct NTerminalClusters: Sendable {
    /// Above every code point.
    private static let first: UInt32 = 0x20_0000
    private static let limit = 50_000

    private var texts: [String] = []
    private var codes: [String: UInt32] = [:]

    /// The code of a cell's text with `mark` added, or the same code when there is no room for another text.
    mutating func adding(_ mark: UInt32, to code: UInt32) -> UInt32 {
        guard let scalar = Unicode.Scalar(mark) else {
            return code
        }
        var text = self.text(code)
        text.unicodeScalars.append(scalar)
        if let known = codes[text] {
            return known
        }
        guard texts.count < Self.limit else {
            return code
        }
        let added = Self.first + UInt32(texts.count)
        texts.append(text)
        codes[text] = added
        return added
    }

    /// A cell's text; a space for one that was never written.
    func text(_ code: UInt32) -> String {
        if code >= Self.first {
            return texts[Int(code - Self.first)]
        }
        guard code != 0, let scalar = Unicode.Scalar(code) else {
            return " "
        }
        return String(Character(scalar))
    }
}

/// How many cells a character takes: xterm's own rule (Unicode 6), so the grid is the web's.
enum NTerminalWidth {
    private static let wide: [ClosedRange<UInt32>] = [
        0x1100...0x115F, 0x2329...0x232A, 0x2E80...0x303E, 0x3040...0xA4CF, 0xAC00...0xD7A3, 0xF900...0xFAFF,
        0xFE10...0xFE19, 0xFE30...0xFE6F, 0xFF00...0xFF60, 0xFFE0...0xFFE6, 0x20000...0x2FFFD, 0x30000...0x3FFFD,
    ]

    static func of(_ code: UInt32) -> Int {
        if code < 0x7F {
            return code < 0x20 ? 0 : 1
        }
        guard code >= 0xA0, let scalar = Unicode.Scalar(code) else {
            return 0
        }
        if code < 0x300 {
            return 1
        }
        // The vowels and finals of a Hangul syllable join its first letter.
        if (0x1160...0x11FF).contains(code) {
            return 0
        }
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .enclosingMark, .format: return 0
        default: return wide.contains { $0.contains(code) } ? 2 : 1
        }
    }
}
