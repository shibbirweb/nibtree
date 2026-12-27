/// Colors JavaScript and TypeScript the way CodeMirror's parser and `classHighlighter` do on the web: a name's
/// color depends on what it is (declared, a member, a type). It reads the code like a parser but never fails: what it
/// does not understand stays plain, and every bracket ends where its closer is.
///
/// The token helpers are `NCodeReader`'s; expressions, statements, members and types are in the files beside this one.
struct NCodeScript: NCodeReader {
    let sheet: NCodeSheet
    let tokens: [NCodeToken]
    let closers: [Int]
    /// TypeScript, not JavaScript.
    let typed: Bool
    var at = 0
    var depth = 0

    /// `tags`: it may hold elements, as `.jsx` and `.tsx` files do.
    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>, typed: Bool, tags: Bool = false) {
        let tokens = NCodeScriptLexer.tokens(sheet, range, tags: tags)
        var script = NCodeScript(sheet: sheet, tokens: tokens, typed: typed)
        while !script.done {
            let before = script.at
            script.statement()
            if script.at == before {
                script.take()
            }
        }
    }

    private init(sheet: NCodeSheet, tokens: [NCodeToken], typed: Bool) {
        self.sheet = sheet
        self.tokens = tokens
        self.typed = typed
        closers = NCodeToken.closers(of: tokens)
    }

    /// A template's text and what is inside its `${}`: expressions, or types in a type. An element is one too.
    mutating func template(types: Bool = false) {
        take()
        while isNext("${") {
            enclosed { script in
                if types {
                    script.type()
                } else {
                    script.expression(commas: true)
                }
            }
            if peek().kind == .template {
                take()
            }
        }
    }
}
