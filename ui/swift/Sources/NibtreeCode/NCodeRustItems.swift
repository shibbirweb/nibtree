/// Rust's statements and items.
extension NCodeRust {
    /// Statements up to the bracket that closes their block, which stays.
    mutating func statements() {
        while !isDone {
            let unit = sheet.unit(spot)
            if ")]}".utf16.contains(unit) {
                return
            }
            if unit == UInt16(ascii: ";") || unit == UInt16(ascii: ",") {
                sign()
            } else if at("#[") || at("#![") {
                attribute()
            } else if at("#!") {
                mark(to: sheet.skip(from: spot, to: end) { $0 != .newline }, .comment)
            } else if !item() {
                let start = spot
                expression()
                if spot == start {
                    sign()
                }
            }
        }
    }

    /// Inside the block at hand, and its closing bracket.
    mutating func block() {
        guard at("{") else {
            return
        }
        sign()
        statements()
        if at("}") {
            sign()
        }
    }

    /// One item, or false when the word at hand starts none.
    private mutating func item() -> Bool {
        guard let name = peek() else {
            return false
        }
        switch name {
        case "pub": visibility()
        case "unsafe", "async":
            let next = afterWord()
            let items = ["fn ", "impl", "trait ", "extern ", "unsafe "]
            if !items.contains(where: { sheet.has($0, at: next, before: end) }) {
                return false
            }
            word(.keyword)
        case "let":
            word(.keyword)
            pattern()
            annotation()
        case "fn": function()
        case "struct", "enum", "union", "trait", "type":
            if name == "union", !sheet.unit(afterWord()).startsName {
                return false
            }
            definition(name)
        case "impl": implementation()
        case "mod":
            word(.keyword)
            if peek() != nil {
                word(.function)
            }
        case "use":
            word(.keyword)
            use()
        case "const", "static": return constant()
        case "extern":
            word(.keyword)
            _ = literal()
            if keyword("crate"), peek() != nil {
                word(hasAfterWord("as") ? .plain : .function)
                if keyword("as"), peek() != nil {
                    word(.function)
                }
            }
        case "macro_rules" where isMacro(): macro(.keyword)
        default: return false
        }
        return true
    }

    /// `pub(crate)`.
    private mutating func visibility() {
        word(.keyword)
        guard at("(") else {
            return
        }
        sign()
        while !isDone, !at(")") {
            if let name = peek() {
                word(Self.keywords.contains(name) ? .keyword : hasAfterWord("::") ? .type : .plain)
            } else {
                sign()
            }
        }
        sign()
    }

    private mutating func constant() -> Bool {
        let next = afterWord()
        if sheet.unit(next) == UInt16(ascii: "{") {
            return false
        }
        word(.keyword)
        while keyword("ref") || keyword("mut") {}
        if let name = peek(), name == "_" || !Self.keywords.contains(name) {
            word(name == "_" ? .keyword : .function)
            annotation()
        }
        return true
    }

    /// `: Type`, when it is next.
    mutating func annotation() {
        if at(":"), !at("::") {
            sign()
            typed()
        }
    }

    private mutating func function() {
        word(.keyword)
        if peek() != nil {
            word(.function)
        }
        generics()
        parameters()
        if at("->") {
            sign()
            typed()
        }
        whereClause()
    }

    /// `(self, name: Type)`.
    private mutating func parameters() {
        guard at("(") else {
            return
        }
        sign()
        while !isDone, !at(")") {
            let start = spot
            if at("#[") {
                attribute()
            }
            pattern()
            annotation()
            if at(",") || spot == start {
                sign()
            }
        }
        sign()
    }

    private mutating func definition(_ kind: String) {
        word(.keyword)
        if peek() != nil {
            word(.type)
        }
        generics()
        if at(":") {
            sign()
            typed()
        }
        whereClause()
        if at("=") {
            sign()
            typed()
        } else if at("(") {
            fields(isEnum: false)
            whereClause()
        } else if at("{"), kind != "trait" {
            fields(isEnum: kind == "enum")
        }
    }

    /// A struct's fields, a tuple's types or an enum's variants, with their brackets.
    private mutating func fields(isEnum: Bool) {
        let isNamed = at("{")
        sign()
        while !isDone, !")]}".utf16.contains(sheet.unit(spot)) {
            let start = spot
            if at("#[") {
                attribute()
            } else if peek() == "pub" {
                visibility()
            } else if isEnum, peek() != nil {
                word(.plain)
                if at("{") || at("(") {
                    fields(isEnum: false)
                }
                if at("=") {
                    sign()
                    expression()
                }
            } else if isNamed, peek() != nil {
                word(.property)
                annotation()
            } else {
                typed()
            }
            if at(",") || spot == start {
                sign()
            }
        }
        sign()
    }

    private mutating func implementation() {
        word(.keyword)
        generics()
        if at("!") {
            mark(to: spot + 1, .function)
        }
        typed()
        if keyword("for") {
            typed()
        }
        whereClause()
    }

    private mutating func whereClause() {
        guard keyword("where") else {
            return
        }
        while !isDone, !at("{"), !at(";"), !at("=") {
            let start = spot
            typed()
            if at(":") || at(",") || spot == start {
                sign()
            }
        }
    }

    /// `std::{fmt, io::Read as R}`.
    private mutating func use() {
        while !isDone, !at(";") {
            if let name = peek() {
                if hasAfterWord("::") {
                    word(Self.keywords.contains(name) ? .keyword : .type)
                } else if name == "as" || Self.keywords.contains(name) {
                    word(.keyword)
                } else {
                    let next = afterWord()
                    let isRenamed = sheet.has("as", at: next, before: end) && sheet.unit(next + 2).isSpace
                    word(isRenamed ? .plain : .function)
                }
            } else if at("}") || at("{") || at(",") || at("::") || at("*") {
                sign(isPlain: true)
            } else {
                return
            }
        }
    }
}
