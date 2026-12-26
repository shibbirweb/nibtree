import AppKit
import CoreText
import NibtreeTokens

/// The size of a terminal's cells in one font: xterm.js's `DomRenderer`.
@MainActor
struct NTerminalMetrics {
    private struct FaceKey: Hashable {
        let size: CGFloat
        let ligatures, bold, italic: Bool
    }

    private struct WidthKey: Hashable {
        let face: FaceKey
        let text: String
    }

    private static var faces: [FaceKey: NSFont] = [:]
    private static var widths: [WidthKey: CGFloat] = [:]
    private static let mostWidths = 5_000

    /// The fonts changed.
    static func forget() {
        faces = [:]
        widths = [:]
    }

    private nonisolated static let bold = 700
    private nonisolated static let normal = 400

    let fontSize: CGFloat
    let ligatures: Bool
    /// The width of every character of the code font.
    let advance: CGFloat
    let cellHeight: CGFloat
    /// The baseline from a row's top.
    let baseline: CGFloat

    init(fontSize: CGFloat, ligatures: Bool) {
        self.fontSize = fontSize
        self.ligatures = ligatures
        NFontSettings.shared.watch()
        let font = Self.font(FaceKey(size: fontSize, ligatures: ligatures, bold: false, italic: false))
        advance = Self.measure("W", font)
        // WebKit gives a canvas the font's ascent and descent in whole points.
        cellHeight = max(1, font.ascender.rounded() + (-font.descender).rounded())
        baseline = (cellHeight - font.ascender + font.descender) / 2 + font.ascender
    }

    func font(_ style: NTerminalStyle) -> NSFont { Self.font(face(style)) }

    /// How wide a cell's text is on its own.
    func width(_ text: String, _ style: NTerminalStyle) -> CGFloat {
        if text.utf8.count == 1 {
            return advance
        }
        let key = WidthKey(face: face(style), text: text)
        if let width = Self.widths[key] {
            return width
        }
        if Self.widths.count >= Self.mostWidths {
            Self.widths.removeAll(keepingCapacity: true)
        }
        let width = Self.measure(text, Self.font(key.face))
        Self.widths[key] = width
        return width
    }

    private func face(_ style: NTerminalStyle) -> FaceKey {
        FaceKey(
            size: fontSize, ligatures: ligatures, bold: style.marks.contains(.bold),
            italic: style.marks.contains(.italic))
    }

    private static func measure(_ text: String, _ font: NSFont) -> CGFloat {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    private static func font(_ key: FaceKey) -> NSFont {
        if let font = faces[key] {
            return font
        }
        var font = NSampleFont.font(
            family: nil, size: key.size, weight: key.bold ? bold : normal, ligatures: key.ligatures)
        if key.italic {
            let traits = font.fontDescriptor.symbolicTraits.union(.italic)
            font = NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits), size: key.size) ?? font
        }
        faces[key] = font
        return font
    }
}

/// The sizes of a grid, as xterm and its fit addon work them out.
enum NTerminalPlan {
    /// Room the fit addon keeps for the scroll bar.
    static let scrollBar: CGFloat = 14
    private static let leastColumns = 2
    /// `WidthCache` measures a text this many times over, in whole points.
    private static let repeated: CGFloat = 32

    /// A row is a whole number of points wide, which the cells share.
    static func cellWidth(advance: CGFloat, columns: Int) -> CGFloat {
        (advance * CGFloat(columns)).rounded() / CGFloat(columns)
    }

    /// The grid for a terminal in `room`. The web counts the padding at the left as room for columns.
    static func grid(in room: CGSize, advance: CGFloat, cellHeight: CGFloat) -> (columns: Int, rows: Int) {
        let width = (room.width + GMTerminalViewTokens.paddingLeft).rounded(.down) - scrollBar
        var columns = NTerminalCore.columns
        // The web fits twice: when it opens, and once the new columns have changed the width of a cell.
        for _ in 0..<2 {
            columns = max(leastColumns, Int(max(0, width) / cellWidth(advance: advance, columns: columns)))
        }
        return (columns, max(1, Int(room.height / cellHeight)))
    }

    /// The letter spacing that brings a text `natural` points wide to `width`.
    static func spacing(natural: CGFloat, width: CGFloat) -> CGFloat {
        width - (natural * repeated).rounded() / repeated
    }

    /// The scroll bar's slider in a view `height` tall, or nil when all lines are in view.
    static func slider(first: Int, rows: Int, lines: Int, height: CGFloat) -> Range<CGFloat>? {
        guard lines > rows, height > leastSlider else {
            return nil
        }
        let length = max(leastSlider, height * CGFloat(rows) / CGFloat(lines))
        let top = (height - length) * CGFloat(first) / CGFloat(lines - rows)
        return top..<top + length
    }

    /// The first line for a slider whose top is at `top`.
    static func first(sliderTop top: CGFloat, rows: Int, lines: Int, height: CGFloat) -> Int {
        let length = max(leastSlider, height * CGFloat(rows) / CGFloat(max(1, lines)))
        guard lines > rows, height > length else {
            return 0
        }
        let share = min(max(top / (height - length), 0), 1)
        return Int((share * CGFloat(lines - rows)).rounded())
    }

    private static let leastSlider: CGFloat = 20
}

/// A terminal's colors in a theme: the web's `terminalTheme`.
@MainActor
struct NTerminalColors {
    private static let named: [GMColorToken] = [
        .termBlack, .termRed, .termGreen, .termYellow, .termBlue, .termMagenta, .termCyan, .termWhite,
        .termBrightBlack, .termBrightRed, .termBrightGreen, .termBrightYellow, .termBrightBlue, .termBrightMagenta,
        .termBrightCyan, .termBrightWhite,
    ]
    /// The other 240 of the 256: a cube of six steps, then grays.
    private static let fixed: [CGColor] = {
        let steps = [0, 95, 135, 175, 215, 255]
        let cube = (0..<216).map { NTerminalColors.rgb(steps[$0 / 36], steps[$0 / 6 % 6], steps[$0 % 6]) }
        return cube + (0..<24).map { step in
            let gray = 8 + step * 10
            return NTerminalColors.rgb(gray, gray, gray)
        }
    }()
    private static let dimmed = 0.5

    let palette: Palette

    private static func rgb(_ red: Int, _ green: Int, _ blue: Int) -> CGColor {
        CGColor(
            srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }

    /// nil is the theme's own color.
    private func color(_ color: NTerminalColor, bold: Bool = false) -> CGColor? {
        switch color.kind {
        case .standard: return nil
        case .indexed(let index):
            let index = bold && index < 8 ? index + 8 : index
            return index < Self.named.count
                ? palette.cgColor(Self.named[index]) : Self.fixed[index - Self.named.count]
        case .rgb(let red, let green, let blue): return Self.rgb(red, green, blue)
        }
    }

    func ink(_ style: NTerminalStyle) -> CGColor {
        let isBold = style.marks.contains(.bold)
        let isInverse = style.marks.contains(.inverse)
        let ink = color(isInverse ? style.paper : style.ink, bold: isBold)
            ?? palette.cgColor(isInverse ? .termBackground : .termForeground)
        return style.marks.contains(.dim) ? ink.copy(alpha: ink.alpha * Self.dimmed) ?? ink : ink
    }

    /// nil where the terminal's background shows.
    func paper(_ style: NTerminalStyle) -> CGColor? {
        guard style.marks.contains(.inverse) else {
            return color(style.paper)
        }
        return color(style.ink) ?? palette.cgColor(.termForeground)
    }

    func line(_ style: NTerminalStyle) -> CGColor {
        color(style.lineInk) ?? ink(style)
    }
}
