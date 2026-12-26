/// Rust's types, patterns and paths.
extension NCodeRust {
    /// Runs `read` one level deeper. Odd code may go deeper than the stack: from a hundred on this steps over a bracket
    /// with all that is in it, or over one token.
    mutating func deeper(_ read: (inout NCodeRust) -> Void) {
        depth += 1
        defer { depth -= 1 }
        if depth <= 100 {
            read(&self)
            return
        }
        settle()
        let unit = sheet.unit(spot)
        if spot >= end || ")]}".utf16.contains(unit) {
            return
        }
        if "([{".utf16.contains(unit) {
            tokens()
        } else if !literal() {
            if wordEnd() > spot {
                word(.plain)
            } else {
                sign()
            }
        }
    }

    /// `<'a, T: Clone>`, when it is next.
    mutating func generics() {
        guard at("<") else {
            return
        }
        mark(to: spot + 1, .plain)
        while !isDone, !at(">") {
            let start = spot
            if keyword("const"), peek() != nil {
                word(.function)
            } else {
                typed()
            }
            if at("=") || at(":") {
                mark(to: spot + 1, at("=") ? .symbol : .plain)
            } else if at(",") || spot == start {
                if ");{".utf16.contains(sheet.unit(spot)) {
                    return
                }
                sign()
            }
        }
        if at(">") {
            mark(to: spot + 1, .plain)
        }
    }

    /// One type, with its `+` bounds. `isCast`: a sign after it is the expression's.
    mutating func typed(isCast: Bool = false) {
        deeper { $0.readType(isCast: isCast) }
    }

    private mutating func readType(isCast: Bool) {
        var hasName = false
        while !isDone {
            let unit = sheet.unit(spot)
            if isCast, hasName, "*+?!~&".utf16.contains(unit) {
                return
            }
            if let name = peek() {
                if name == "for", !hasAfterWord("<") {
                    return
                }
                if name == "where" {
                    return
                }
                if isMacro() {
                    macro(.function)
                } else {
                    let isKeyword = Self.keywords.contains(name)
                    word(isKeyword ? .keyword : .type)
                    hasName = !isKeyword
                }
            } else if unit == UInt16(ascii: "<") {
                generics()
            } else if unit == UInt16(ascii: "(") || unit == UInt16(ascii: "[") {
                typeList()
            } else if unit == UInt16(ascii: "&") {
                mark(to: spot + 1, .symbol)
            } else if at("->") || at("::") || at("...") {
                sign()
            } else if "*+?!~".utf16.contains(unit), !at("+="), !at("*=") {
                mark(to: spot + 1, unit == UInt16(ascii: "!") ? .function : .plain)
            } else if unit == UInt16(ascii: "'") || unit.isDigit || unit == UInt16(ascii: "\"") {
                if unit == UInt16(ascii: "'") {
                    lifetime()
                } else {
                    _ = literal()
                }
            } else {
                return
            }
        }
    }

    /// `'a`, also before the colon of its bounds, where it is no label.
    private mutating func lifetime() {
        mark(to: sheet.skip(from: spot + 1, to: end) { $0.startsName || $0.isDigit }, .plain)
    }

    /// `(A, B)`, `[u8; 4]`.
    private mutating func typeList() {
        sign()
        while !isDone, !")]}".utf16.contains(sheet.unit(spot)) {
            let start = spot
            if peek() != nil, hasAfterWord(":"), !hasAfterWord("::") {
                // The name of a function type's parameter.
                word(.function)
                sign()
            }
            typed()
            if at(";") {
                sign()
                expression()
            }
            if at(",") || spot == start {
                sign()
            }
        }
        sign()
    }

    /// A pattern, up to what ends it. `isClosure`: a `|` closes the closure's parameters.
    mutating func pattern(isClosure: Bool = false) {
        deeper { $0.readPattern(isClosure: isClosure) }
    }

    private mutating func readPattern(isClosure: Bool) {
        while !isDone {
            let unit = sheet.unit(spot)
            if let name = peek() {
                if name == "if" || name == "in" {
                    return
                }
                patternWord(name)
            } else if at("::") || at("..") || unit == UInt16(ascii: "@") {
                sign()
            } else if unit == UInt16(ascii: "|") {
                if isClosure {
                    return
                }
                mark(to: spot + 1, .plain)
            } else if unit == UInt16(ascii: "&") || unit == UInt16(ascii: "-") {
                mark(to: spot + 1, .symbol)
            } else if unit == UInt16(ascii: "(") || unit == UInt16(ascii: "[") || unit == UInt16(ascii: "{") {
                patternList()
            } else if !literal() {
                return
            }
        }
    }

    private mutating func patternWord(_ name: String) {
        if name == "true" || name == "false" {
            word(.constant)
        } else if Self.keywords.contains(name) {
            word(.keyword)
        } else if isMacro() {
            macro(.function)
        } else if hasAfterWord("::") || hasAfterWord("(") || hasAfterWord("{") {
            word(.type)
        } else {
            // The end of a path names what is there; a name alone is made here.
            let isPath = sheet.has("::", at: spot - 2, before: end)
            word(isPath ? .plain : .function)
        }
    }

    private mutating func patternList() {
        let isNamed = at("{")
        sign()
        while !isDone, !")]}".utf16.contains(sheet.unit(spot)) {
            let start = spot
            if isNamed, peek() != nil, hasAfterWord(":"), !hasAfterWord("::") {
                word(.property)
                sign()
            }
            pattern()
            if at(",") || spot == start {
                sign()
            }
        }
        sign()
    }

    // MARK: Escapes

    /// The web gives the escapes in a string in double quotes no color.
    func bareEscapes(_ range: Range<Int>) {
        let first = "bc".utf16.contains(sheet.unit(range.lowerBound)) ? range.lowerBound + 1 : range.lowerBound
        guard sheet.unit(first) == UInt16(ascii: "\"") else {
            return
        }
        var spot = first + 1
        while spot < range.upperBound {
            guard sheet.unit(spot) == UInt16(ascii: "\\") else {
                spot += 1
                continue
            }
            var stop = spot + 2
            if sheet.unit(spot + 1) == UInt16(ascii: "x") {
                stop += 2
            } else if sheet.unit(spot + 1) == UInt16(ascii: "u"), sheet.unit(spot + 2) == UInt16(ascii: "{") {
                stop = sheet.skip(from: spot, to: range.upperBound - 1) { $0 != UInt16(ascii: "}") } + 1
            }
            sheet.mark(spot..<min(stop, range.upperBound), .plain)
            spot = stop
        }
    }
}
