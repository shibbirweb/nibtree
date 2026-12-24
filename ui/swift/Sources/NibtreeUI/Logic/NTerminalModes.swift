/// A program's switches, its colors and its title.
extension NTerminalCore {
    mutating func setModes(_ sequence: NTerminalSequence, on: Bool) {
        for param in sequence.params {
            switch param.first ?? 0 {
            case 4: modes.inserts = on
            case 20: modes.newLine = on
            default: break
            }
        }
    }

    mutating func setPrivateModes(_ sequence: NTerminalSequence, on: Bool) {
        for param in sequence.params {
            switch param.first ?? 0 {
            case 1: modes.applicationCursor = on
            case 6:
                modes.origin = on
                grid.x = 0
                grid.y = on ? grid.top : 0
            case 7: modes.wraps = on
            case 9: modes.mouse = on ? .presses : .none
            case 25:
                modes.showsCursor = on
                modes.cursorIsReady = true
            case 1000: modes.mouse = on ? .clicks : .none
            case 1002: modes.mouse = on ? .drags : .none
            case 1003: modes.mouse = on ? .moves : .none
            case 1004: modes.focus = on
            case 1006: modes.mouseIsText = on
            case 47, 1047: showAlternate(on)
            case 1048: keepCursor(on)
            case 1049:
                if on {
                    saveCursor()
                    showAlternate(true)
                } else {
                    showAlternate(false)
                    restoreCursor()
                }
            case 2004: modes.bracketedPaste = on
            default: break
            }
        }
    }

    private mutating func keepCursor(_ saves: Bool) {
        if saves {
            saveCursor()
        } else {
            restoreCursor()
        }
    }

    // MARK: Colors and marks

    mutating func restyle(_ params: [[Int]]) {
        var index = 0
        while index < params.count {
            let group = params[index]
            let code = group.first ?? 0
            index += 1
            if code == 38 || code == 48 || code == 58 {
                // 38:2::r:g:b in one, or 38;2;r;g;b over several.
                let isWhole = group.count > 1
                let rest = isWhole ? Array(group.dropFirst()) : params[index...].prefix(4).map { $0.first ?? 0 }
                if !isWhole {
                    index += rest.first == 5 ? 2 : rest.first == 2 ? 4 : 0
                }
                if let color = Self.color(rest) {
                    paint(color, code: code)
                }
            } else {
                restyle(code, sub: group.count > 1 ? group[1] : nil)
            }
        }
    }

    private static func color(_ parts: [Int]) -> NTerminalColor? {
        if parts.first == 5, parts.count > 1 {
            return .indexed(parts[1])
        }
        guard parts.first == 2, parts.count > 3 else {
            return nil
        }
        let rgb = Array(parts.suffix(3))
        return .rgb(red: rgb[0], green: rgb[1], blue: rgb[2])
    }

    private mutating func paint(_ color: NTerminalColor, code: Int) {
        switch code {
        case 38: style.ink = color
        case 48: style.paper = color
        default: style.lineInk = color
        }
    }

    private mutating func restyle(_ code: Int, sub: Int?) {
        switch code {
        case 0: style = NTerminalStyle()
        case 1: style.marks.insert(.bold)
        case 2: style.marks.insert(.dim)
        case 3: style.marks.insert(.italic)
        case 4: style.underline = NTerminalStyle.Underline(rawValue: UInt8(min(max(sub ?? 1, 0), 255))) ?? .single
        case 7: style.marks.insert(.inverse)
        case 8: style.marks.insert(.invisible)
        case 9: style.marks.insert(.strike)
        case 21: style.underline = .double
        case 22: style.marks.subtract([.bold, .dim])
        case 23: style.marks.remove(.italic)
        case 24: style.underline = .none
        case 27: style.marks.remove(.inverse)
        case 28: style.marks.remove(.invisible)
        case 29: style.marks.remove(.strike)
        case 30...37: style.ink = .indexed(code - 30)
        case 39: style.ink = .standard
        case 40...47: style.paper = .indexed(code - 40)
        case 49: style.paper = .standard
        case 53: style.marks.insert(.overline)
        case 55: style.marks.remove(.overline)
        case 59: style.lineInk = .standard
        case 90...97: style.ink = .indexed(code - 90 + 8)
        case 100...107: style.paper = .indexed(code - 100 + 8)
        default: break
        }
    }

    // MARK: Operating system commands

    /// A title, or a program asking for the text, background or cursor color (10, 11 and 12), as editors do to tell a
    /// dark theme from a light one.
    mutating func system(_ command: [UInt8]) {
        let parts = command.split(separator: UInt8(ascii: ";"), maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, let kind = Int(String(decoding: parts[0], as: UTF8.self)) else {
            return
        }
        switch kind {
        case 0, 2: title = String(decoding: parts[1], as: UTF8.self)
        case 10...12 where parts[1].elementsEqual([UInt8(ascii: "?")]): asked.append(kind)
        default: break
        }
    }
}
