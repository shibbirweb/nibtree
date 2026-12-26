/// Colors SQL the way the standard dialect of CodeMirror's `sql()` does: word by word, without a grammar.
enum NCodeSQL {
    private static func words(_ text: String) -> Set<String> {
        Set(text.split(separator: " ").map(String.init))
    }

    private static let types = words(
        "array binary bit boolean char character clob date decimal double float int integer interval large national "
            + "nchar nclob numeric object precision real smallint time timestamp varchar varying")
    private static let keywords = words(
        "absolute action add after all allocate alter and any are as asc assertion at authorization before begin "
            + "between both breadth by call cascade cascaded case cast catalog check close collate collation column "
            + "commit condition connect connection constraint constraints constructor continue corresponding count "
            + "create cross cube current current_date current_default_transform_group "
            + "current_transform_group_for_type current_path current_role current_time current_timestamp current_user "
            + "cursor cycle data day deallocate declare default deferrable deferred delete depth deref desc describe "
            + "descriptor deterministic diagnostics disconnect distinct do domain drop dynamic each else elseif end "
            + "equals escape except exception exec execute exists exit external fetch first for foreign found from "
            + "free full function general get global go goto grant group grouping handle having hold hour identity if "
            + "immediate in indicator initially inner inout input insert intersect into is isolation join key "
            + "language last lateral leading leave left level like limit local localtime localtimestamp locator loop "
            + "map match method minute modifies module month names natural nesting new next no none not of old on "
            + "only open option or order ordinality out outer output overlaps pad parameter partial path prepare "
            + "preserve primary prior privileges procedure public read reads recursive redo ref references "
            + "referencing relative release repeat resignal restrict result return returns revoke right role "
            + "rollback rollup routine row rows savepoint schema scroll search second section select session "
            + "session_user set sets signal similar size some space specific specifictype sql sqlexception sqlstate "
            + "sqlwarning start state static system_user table temporary then timezone_hour timezone_minute to "
            + "trailing transaction translation treat trigger under undo union unique unnest until update usage user "
            + "using value values view when whenever where while with without work write year zone null unknown")
    private static let operators = Set("*+-%<>!=&|~^/".utf16)
    private static let quote = UInt16(ascii: "'")
    private static let dot = UInt16(ascii: ".")

    private static func isWord(_ unit: UInt16) -> Bool {
        unit.isLetter || unit.isDigit || unit == UInt16(ascii: "_")
    }

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        let end = range.upperBound
        var spot = range.lowerBound
        while spot < end {
            let (stop, ink) = token(sheet, spot, end)
            if ink != .plain {
                sheet.mark(spot..<stop, ink)
            }
            spot = max(spot + 1, stop)
        }
    }

    /// The end of the token at `spot`, and its ink.
    private static func token(_ sheet: NCodeSheet, _ spot: Int, _ end: Int) -> (Int, NCodeInk) {
        let unit = sheet.unit(spot)
        let next = spot + 1 < end ? sheet.unit(spot + 1) : 0
        let lower = unit | 0x20
        if unit == quote || unit == UInt16(ascii: "\"") {
            return (sheet.quoteEnd(from: spot, to: end, escapes: false), .string)
        }
        if sheet.has("--", at: spot, before: end) {
            return (sheet.skip(from: spot, to: end) { $0 != .newline }, .comment)
        }
        if sheet.has("/*", at: spot, before: end) {
            return (commentEnd(sheet, spot + 2, end), .comment)
        }
        if lower == UInt16(ascii: "e"), next == quote {
            return (escapedEnd(sheet, spot + 2, end), .string)
        }
        if lower == UInt16(ascii: "b"), next == quote || next == UInt16(ascii: "\"") {
            let bits = sheet.skip(from: spot + 2, to: end) { $0 == UInt16(ascii: "0") || $0 == UInt16(ascii: "1") }
            return (bits < end && sheet.unit(bits) == next ? bits + 1 : bits, .number)
        }
        let isHex = unit == UInt16(ascii: "0") && next | 0x20 == UInt16(ascii: "x")
        if isHex || (lower == UInt16(ascii: "x") && next == quote) {
            let digits = sheet.skip(from: spot + 2, to: end) {
                $0.isDigit || (UInt16(ascii: "a")...UInt16(ascii: "f")).contains($0 | 0x20)
            }
            return (!isHex && digits < end && sheet.unit(digits) == quote ? digits + 1 : digits, .number)
        }
        if unit.isDigit || (unit == dot && next.isDigit) {
            return (numberEnd(sheet, spot, end), .number)
        }
        if operators.contains(unit) {
            return (sheet.skip(from: spot, to: end) { operators.contains($0) }, .symbol)
        }
        if unit == UInt16(ascii: "?") {
            // `?name`, which may be quoted.
            let start = next == unit ? spot + 2 : spot + 1
            let first = start < end ? sheet.unit(start) : 0
            if [quote, UInt16(ascii: "\""), UInt16(ascii: "`")].contains(first) {
                return (sheet.quoteEnd(from: start, to: end, escapes: false), .plain)
            }
            return (sheet.skip(from: start, to: end, while: isWord), .plain)
        }
        guard unit.isLetter else {
            return (spot + 1, .plain)
        }
        let stop = sheet.skip(from: spot, to: end, while: isWord)
        // A part of a longer name is a name.
        let isPart = (stop < end && sheet.unit(stop) == dot) || sheet.unit(spot - 1) == dot
        return (stop, isPart ? .plain : ink(of: sheet.string(spot..<stop).lowercased()))
    }

    private static func ink(of word: String) -> NCodeInk {
        if word == "true" || word == "false" {
            return .constant
        }
        return keywords.contains(word) ? .keyword : types.contains(word) ? .type : .plain
    }

    /// Comments nest.
    private static func commentEnd(_ sheet: NCodeSheet, _ start: Int, _ end: Int) -> Int {
        var (stop, depth) = (start, 1)
        while stop < end {
            if sheet.has("*/", at: stop, before: end) {
                depth -= 1
                stop += 2
                if depth == 0 {
                    return stop
                }
            } else if sheet.has("/*", at: stop, before: end) {
                depth += 1
                stop += 2
            } else {
                stop += 1
            }
        }
        return end
    }

    /// `E'it\'s'`, whose text may go on in the next line.
    private static func escapedEnd(_ sheet: NCodeSheet, _ start: Int, _ end: Int) -> Int {
        var stop = start
        while stop < end, sheet.unit(stop) != quote {
            stop += sheet.unit(stop) == UInt16(ascii: "\\") ? 2 : 1
        }
        return min(stop + 1, end)
    }

    private static func numberEnd(_ sheet: NCodeSheet, _ start: Int, _ end: Int) -> Int {
        var sawDot = false
        var stop = sheet.skip(from: start, to: end) { unit in
            if unit == dot, !sawDot {
                sawDot = true
                return true
            }
            return unit.isDigit
        }
        if stop < end, sheet.unit(stop) | 0x20 == UInt16(ascii: "e") {
            stop += 1
            if stop < end, sheet.unit(stop) == UInt16(ascii: "+") || sheet.unit(stop) == UInt16(ascii: "-") {
                stop += 1
            }
            stop = sheet.skip(from: stop, to: end) { $0.isDigit }
        }
        return stop
    }
}
