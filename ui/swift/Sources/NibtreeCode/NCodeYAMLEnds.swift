/// Where YAML's keys and values end. A word without quotes may hold spaces and go on in the next line.
extension NCodeYAML {
    private static let flowSigns = Set(",[]{}".utf16)
    /// The signs a word cannot start with. `-`, `?` and `:` may, before another letter.
    private static let signs = Set("!\"#%&'*,-:>?@[]`{|}".utf16)

    private static let noAddress = Set("\"<>\\^`{|}".utf16)

    /// A unit that a word may hold.
    private func isSafe(_ index: Int, inFlow: Bool) -> Bool {
        guard index < end else {
            return false
        }
        let unit = sheet.unit(index)
        return unit > 32 && !(inFlow && Self.flowSigns.contains(unit))
    }

    func isPlainStart(_ start: Int, inFlow: Bool) -> Bool {
        guard start < end, sheet.unit(start) > 32 else {
            return false
        }
        let unit = sheet.unit(start)
        if unit == UInt16(ascii: "-") || unit == UInt16(ascii: "?") || unit == UInt16(ascii: ":") {
            return isSafe(start + 1, inFlow: inFlow)
        }
        return !Self.signs.contains(unit)
    }

    /// Where the word that starts here ends, or `start` when none does. `isKey`: on this line, and not in brackets.
    func plainEnd(_ start: Int, isKey: Bool, indent: Int) -> Int {
        let inFlow = !isKey && self.inFlow
        guard isPlainStart(start, inFlow: inFlow) else {
            return start
        }
        var stop = start + 1
        while stop < end {
            var next = stop
            var lineIndent = indent + 1
            while next < end, [9, 10, 13, 32].contains(sheet.unit(next)) {
                if sheet.unit(next) == 10 || sheet.unit(next) == 13 {
                    if isKey {
                        return stop
                    }
                    lineIndent = 0
                } else {
                    lineIndent += 1
                }
                next += 1
            }
            guard next < end else {
                break
            }
            let unit = sheet.unit(next)
            let goesOn: Bool
            switch unit {
            case UInt16(ascii: ":"): goesOn = isSafe(next + 1, inFlow: inFlow)
            case UInt16(ascii: "#"): goesOn = sheet.unit(next - 1) != 32
            default: goesOn = isSafe(next, inFlow: inFlow)
            }
            if !goesOn || (!inFlow && lineIndent <= indent) {
                break
            }
            if lineIndent == 0, !inFlow, isMarker("---", at: next) || isMarker("...", at: next) {
                break
            }
            if isKey, Self.flowSigns.contains(unit) || next > start + 1024 {
                return stop
            }
            stop = next + 1
        }
        return stop
    }

    /// Where the colon is that makes what starts here a key, on this line.
    func colonAfterKey() -> Int? {
        var stop = spot
        reading: while let next = unit(stop) {
            switch next {
            case 32, 9:
                if stop == spot {
                    return nil
                }
                stop += 1
            case UInt16(ascii: "!"): stop = tagEnd(stop)
            case UInt16(ascii: "&"): stop = anchorEnd(stop)
            case UInt16(ascii: "*"):
                stop = anchorEnd(stop)
                break reading
            case UInt16(ascii: "\""), UInt16(ascii: "'"):
                guard let close = quoteEnd(stop, isOneLine: true) else {
                    return nil
                }
                stop = close
                break reading
            case UInt16(ascii: "["), UInt16(ascii: "{"):
                guard let close = bracketEnd(stop) else {
                    return nil
                }
                stop = close
                break reading
            default:
                stop = plainEnd(stop, isKey: true, indent: 0)
                break reading
            }
        }
        stop = skipBlanks(stop)
        return unit(stop) == UInt16(ascii: ":") && isGap(unit(stop + 1)) ? stop : nil
    }

    func tagEnd(_ start: Int) -> Int {
        let isLong = unit(start + 1) == UInt16(ascii: "<")
        let first = isLong ? start + 2 : start + 1
        let stop = sheet.skip(from: first, to: end) { unit in
            guard unit > 32, unit < 127, !Self.noAddress.contains(unit) else {
                return false
            }
            return isLong || unit != UInt16(ascii: ",")
        }
        return isLong && unit(stop) == UInt16(ascii: ">") ? stop + 1 : stop
    }

    func anchorEnd(_ start: Int) -> Int {
        sheet.skip(from: start + 1, to: end) { !$0.isSpace && !",[]{}".utf16.contains($0) }
    }

    /// After the closing quote; nil when it is not on this line and must be.
    func quoteEnd(_ start: Int, isOneLine: Bool) -> Int? {
        let quote = sheet.unit(start)
        var stop = start + 1
        while stop < end {
            let next = sheet.unit(stop)
            stop += 1
            if next == quote {
                if quote == UInt16(ascii: "'"), unit(stop) == quote {
                    stop += 1
                } else {
                    return stop
                }
            } else if next == UInt16(ascii: "\\"), quote == UInt16(ascii: "\"") {
                stop += 1
            } else if isOneLine, isBreak(next) || stop >= start + 1024 {
                return nil
            }
        }
        return end
    }

    func bracketEnd(_ start: Int) -> Int? {
        var closers: [UInt16] = []
        var stop = start
        while stop < min(end, start + 1024) {
            let next = sheet.unit(stop)
            switch next {
            case UInt16(ascii: "["), UInt16(ascii: "{"): closers.append(next + 2)
            case UInt16(ascii: "]"), UInt16(ascii: "}"):
                guard closers.popLast() == next else {
                    return nil
                }
                if closers.isEmpty {
                    return stop + 1
                }
            case UInt16(ascii: "\""), UInt16(ascii: "'"):
                guard let close = quoteEnd(stop, isOneLine: true) else {
                    return nil
                }
                stop = close
                continue
            case 10, 13: return nil
            default: break
            }
            stop += 1
        }
        return nil
    }
}
